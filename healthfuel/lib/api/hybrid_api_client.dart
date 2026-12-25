part of 'offline_api_client.dart';

class HybridSyncStatus {
  const HybridSyncStatus({this.online = false, this.syncing = false,
    this.pending = 0, this.message = '', this.conflictId, this.localDescription,
    this.serverDescription, this.canKeepLocal = false, this.needsLogin = false});
  final bool online, syncing, canKeepLocal, needsLogin;
  final int pending;
  final String message;
  final String? conflictId, localDescription, serverDescription;
}

/// Android: the server is the account authority. A local SQLite projection
/// is usable with the same account even when the API cannot be reached.
/// All requests, cache updates and queue processing are serialized per client.
class HybridApiClient extends OfflineApiClient {
  HybridApiClient({ApiClient? remote, super.databasePath, super.catalogLoader,
    super.passwordIterations, FlutterSecureStorage? secureStorage})
      : _remote = remote ?? ApiClient(),
        _secure = secureStorage ?? const FlutterSecureStorage();

  final ApiClient _remote;
  final FlutterSecureStorage _secure;
  final ValueNotifier<HybridSyncStatus> syncStatus = ValueNotifier(const HybridSyncStatus());
  Future<void> _tail = Future.value();
  Timer? _timer;
  bool _online = false, _backgroundQueued = false;
  DateTime? _lastAttempt, _catalogAt;
  String? _catalogUser;
  static const _accessSeconds = 7 * 24 * 60 * 60;
  static const _kinds = ['profile', 'product', 'recipe', 'diary_entry', 'recipe_favorites'];

  @override
  String get _databaseName => 'healthfuel_hybrid_v1.db';
  @override
  String get sessionPrefix => 'hybrid_';
  @override
  bool get isOffline => !_online;

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return result;
  }

  @override
  Future<Database> _open() async {
    final db = await super._open();
    await db.execute('CREATE TABLE IF NOT EXISTS verified_accounts (owner TEXT PRIMARY KEY REFERENCES accounts(id) ON DELETE CASCADE, verified_until INTEGER NOT NULL)');
    await db.execute('CREATE TABLE IF NOT EXISTS sync_revisions (owner TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE, id TEXT NOT NULL, rev TEXT NOT NULL, PRIMARY KEY(owner,id))');
    await db.execute('CREATE TABLE IF NOT EXISTS sync_queue (seq INTEGER PRIMARY KEY AUTOINCREMENT, owner TEXT NOT NULL REFERENCES accounts(id) ON DELETE CASCADE, id TEXT NOT NULL, operation_id TEXT NOT NULL UNIQUE, document TEXT, conflict TEXT)');
    await db.execute('CREATE INDEX IF NOT EXISTS sync_queue_owner ON sync_queue(owner,seq)');
    return db;
  }

  String _remoteKey(String uid) => 'healthfuel_server_jwt_$uid';

  static bool _unavailable(Object e) =>
      e is TimeoutException || e is SocketException || e is http.ClientException ||
      (e is ApiException && e.statusCode >= 500);

  static bool _authRejected(Object e) => e is ApiException &&
      (e.statusCode == 401 || e.statusCode == 403);

  @override
  void setToken(String? token) {
    super.setToken(token);
    _timer?.cancel();
    _timer = null;
    _lastAttempt = null;
    if (token == null) {
      _remote.setToken(null);
      _online = false;
      syncStatus.value = const HybridSyncStatus();
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _scheduleSync());
    _scheduleSync(force: true);
  }

  @override
  Future<void> revokeLocalSession(String token) => _serial(() => super.revokeLocalSession(token));

  @override
  Future<bool> validateLocalSession(String token) => _serial(() async {
    final db = await _db;
    final uid = await _sessionUser(db, token);
    if (uid == null) return false;
    final rows = await db.query('verified_accounts', where:'owner = ?',whereArgs:[uid],limit:1);
    return rows.isNotEmpty && (rows.first['verified_until'] as int) > OfflineApiClient._seconds();
  });

  Future<Json> _signIn(Json body, bool register) async {
    final email = OfflineApiClient._string(body,'email').toLowerCase();
    final password = body['password'];
    if (password is! String || password.isEmpty || password.length > 128) {
      OfflineApiClient._fail('Введите корректный пароль');
    }
    final db = await _db;
    Json response;
    try {
      // Only a transport/server outage permits the local password check.
      // An authoritative 400/401/403/404 is never bypassed.
      await _remote.get('/health').timeout(const Duration(seconds: 3));
      response = await _remote.post(register ? '/auth/register' : '/auth/login',
        body: {'email':email,'password':password});
    } catch (e) {
      if (!_unavailable(e)) rethrow;
      _online = false;
      if (register) {
        OfflineApiClient._fail('Для регистрации необходимо подключение к серверу. Если аккаунт уже был создан, попробуйте войти позже.',503);
      }
      final account = await db.query('accounts',where:'email = ?',whereArgs:[email],limit:1);
      if (account.isEmpty) OfflineApiClient._fail('Первый вход в аккаунт требует подключения к серверу',503);
      final uid = account.first['id'] as String;
      final verified = await db.query('verified_accounts',where:'owner = ?',whereArgs:[uid],limit:1);
      if (verified.isEmpty || (verified.first['verified_until'] as int) <= OfflineApiClient._seconds()) {
        OfflineApiClient._fail('Истёк срок автономного доступа. Подключитесь к серверу и войдите снова',401);
      }
      final result = await super._auth(db,body,false);
      await db.update('accounts',{'session_expires':verified.first['verified_until']},
        where:'id = ?',whereArgs:[uid]);
      return result;
    }

    final uid = response['user_id'] as String;
    final jwt = response['access_token'] as String;
    _remote.setToken(jwt);
    // Initial snapshot is mandatory. A different/old server must not
    // accidentally initialize an empty copy of a real account.
    final initial = await _remote.get('/sync/snapshot',authorized:true);
    if (initial['user_id'] != uid) OfflineApiClient._fail('Сервер вернул данные другого аккаунта',502);
    final existing = await db.query('accounts',where:'email = ?',whereArgs:[email],limit:1);
    if (existing.isNotEmpty && existing.first['id'] != uid) {
      OfflineApiClient._fail('Серверный аккаунт с этим email был заменён. Старый локальный архив сохранён. Обратитесь к разработчику.',409);
    }
    final salt = OfflineApiClient._random(24);
    final hash = await OfflineApiClient._passwordHash(password,salt,passwordIterations);
    final token = OfflineApiClient._random(32);
    final sessionHash = await OfflineApiClient._digest(token);
    final expiry = OfflineApiClient._seconds() + _accessSeconds;
    await _secure.write(key:_remoteKey(uid),value:jwt);
    await db.transaction((tx) async {
      final values = <String,Object?>{'email':email,'salt':salt,'password_hash':hash,
        'iterations':passwordIterations,'session_hash':sessionHash,'session_expires':expiry};
      final row = await tx.query('accounts',where:'id = ?',whereArgs:[uid],limit:1);
      if(row.isEmpty) {
        await tx.insert('accounts',{'id':uid,...values});
      } else {
        // UPDATE, not REPLACE: preserve child rows and unsent operations.
        await tx.update('accounts',values,where:'id = ?',whereArgs:[uid]);
      }
      await tx.insert('verified_accounts',{'owner':uid,'verified_until':expiry},
        conflictAlgorithm:ConflictAlgorithm.replace);
      await _mergeSnapshot(tx,uid,initial);
    });
    _online = true;
    return {'access_token':token,'token_type':'bearer','user_id':uid};
  }

  @override
  Future<void> _recordChange(DatabaseExecutor tx,String id,String uid,Json? doc) async {
    // The local data and queue entry commit in a single SQLite transaction.
    await tx.insert('sync_queue',{'owner':uid,'id':id,'operation_id':OfflineApiClient._random(),
      'document':doc==null?null:jsonEncode(doc)});
  }

  Future<String?> _revision(DatabaseExecutor tx,String uid,String id) async {
    final rows=await tx.query('sync_revisions',columns:['rev'],
      where:'owner = ? AND id = ?',whereArgs:[uid,id],limit:1);
    return rows.isEmpty?null:rows.first['rev'] as String;
  }

  Future<void> _setRevision(DatabaseExecutor tx,String uid,String id,String? rev) async {
    if(rev==null) {
      await tx.delete('sync_revisions',where:'owner = ? AND id = ?',whereArgs:[uid,id]);
    } else {
      await tx.insert('sync_revisions',{'owner':uid,'id':id,'rev':rev},conflictAlgorithm:ConflictAlgorithm.replace);
    }
  }

  Json? _decodeDoc(Object? value) => value==null?null:Map<String,dynamic>.from(jsonDecode(value as String) as Map);

  Future<void> _applyEnvelope(DatabaseExecutor tx,String uid,String id,Json envelope,
      {required bool replaceLocal}) async {
    final raw=envelope['document'];
    final doc=raw==null?null:Map<String,dynamic>.from(raw as Map);
    final rev=envelope['rev'] as String?;
    if(doc!=null && (doc['_id']!=id || doc['user_id']!=uid ||
        !_kinds.contains(doc['type']) || rev==null)) {
      OfflineApiClient._fail('Некорректная принадлежность данных сервера',502);
    }
    if(doc==null && rev!=null) OfflineApiClient._fail('Некорректный ответ синхронизации',502);
    await _setRevision(tx,uid,id,rev);
    if(!replaceLocal) return;
    if(doc==null) {
      await tx.delete('documents',where:'owner = ? AND id = ?',whereArgs:[uid,id]);
    } else {
      await _writeLocal(tx,doc,uid);
    }
  }

  Future<void> _mergeSnapshot(DatabaseExecutor tx,String uid,Json snapshot) async {
    if(snapshot['user_id']!=uid) OfflineApiClient._fail('Некорректный аккаунт синхронизации',502);
    final pending=(await tx.query('sync_queue',columns:['id'],where:'owner = ?',whereArgs:[uid]))
      .map((r)=>r['id'] as String).toSet();
    final remoteIds=<String>{};
    for(final raw in snapshot['items'] as List) {
      final env=Map<String,dynamic>.from(raw as Map);
      final doc=Map<String,dynamic>.from(env['document'] as Map);
      final id=doc['_id'] as String;
      remoteIds.add(id);
      // The base revision of pending operations must NOT advance on a pull.
      if(pending.contains(id)) continue;
      await _applyEnvelope(tx,uid,id,env,replaceLocal:true);
    }
    final local=await tx.query('documents',columns:['id'],where:'owner = ?',whereArgs:[uid]);
    for(final row in local) {
      final id=row['id'] as String;
      if(!pending.contains(id) && !remoteIds.contains(id)) {
        await tx.delete('documents',where:'owner = ? AND id = ?',whereArgs:[uid,id]);
        await _setRevision(tx,uid,id,null);
      }
    }
  }

  bool _isPublic(Json doc) => ['product','recipe'].contains(doc['type'])
    && doc['user_id']==null && doc['source']!='manual' && doc['source']!='user'
    && doc['_id'] is String && !(doc['_id'] as String).contains(':user:')
    && (doc['_id'] as String).startsWith('${doc['type']}:');

  Future<void> _mergeCatalog(Database db,Json data) async {
    final items=<Json>[
      for(final raw in [...(data['products'] as List),...(data['recipes'] as List)])
        Map<String,dynamic>.from(raw as Map),
    ];
    if(items.isEmpty) OfflineApiClient._fail('Серверный каталог пуст',502);
    // Validate all items before updating the catalogue. Drop only public rows.
    for(final d in items) {
      if(!_isPublic(d)) OfflineApiClient._fail('Некорректный публичный каталог',502);
      OfflineApiClient._nutrition(d);
      if(d['type']=='recipe' && d['nutrition_basis']!='per_100g') {
        OfflineApiClient._fail('КБЖУ рецептов должны быть на 100 г',502);
      }
    }
    await db.transaction((tx) async {
      await tx.delete('documents',where:'owner IS NULL');
      final batch=tx.batch();
      for(final d in items) {
        batch.insert('documents',{'id':d['_id'],'kind':d['type'],'owner':null,'body':jsonEncode(d)},
          conflictAlgorithm:ConflictAlgorithm.abort);
      }
      await batch.commit(noResult:true);
    });
  }

  static String _describe(Json? doc) {
    if(doc==null) return 'Документ отсутствует';
    switch(doc['type']) {
      case 'profile': return 'Профиль: ${doc['name']}, вес ${doc['weight']} кг';
      case 'diary_entry': return '${doc['product_name']}, ${doc['amount']} ${doc['unit']=='portion'?'порц.':'г'}, ${doc['meal_type']}';
      case 'recipe_favorites': return 'Избранное: ${(doc['recipe_ids'] as List? ?? []).length} рецептов';
      default: return (doc['name'] ?? doc['type']).toString();
    }
  }

  Future<void> _publish(Database db,String uid,{bool syncing=false,String message='',bool needsLogin=false}) async {
    final rows=await db.query('sync_queue',where:'owner = ?',whereArgs:[uid],orderBy:'seq');
    final conflicts=rows.where((r)=>r['conflict']!=null).toList();
    final blocked=conflicts.isEmpty?null:conflicts.first;
    Json? conflict;
    Json? local;
    if(blocked!=null) {
      conflict=_decodeDoc(blocked['conflict']);
      local=await _doc(db,blocked['id'] as String,uid);
    }
    final server=conflict?['document']==null?null:Map<String,dynamic>.from(conflict!['document'] as Map);
    syncStatus.value=HybridSyncStatus(online:_online,syncing:syncing,pending:rows.length,
      message:message,needsLogin:needsLogin,
      conflictId:blocked?['id'] as String?,
      localDescription:blocked==null?null:_describe(local),
      serverDescription:blocked==null?null:_describe(server),
      canKeepLocal:blocked!=null && server!=null && ['profile','diary_entry','recipe_favorites'].contains(server['type']));
  }

  Future<void> _sync({bool force=false,bool refreshCatalog=false}) async {
    final db=await _db;
    final uid=await _sessionUser(db,_session);
    if(uid==null) return;
    final now=DateTime.now();
    if(!force && _lastAttempt!=null && now.difference(_lastAttempt!).inSeconds<8) {
      await _publish(db,uid,message:syncStatus.value.message,needsLogin:syncStatus.value.needsLogin);
      return;
    }
    _lastAttempt=now;
    final wasOnline=_online;
    await _publish(db,uid,syncing:true);
    try {
      await _remote.get('/health').timeout(const Duration(seconds:3));
      final jwt=await _secure.read(key:_remoteKey(uid));
      if(jwt==null) OfflineApiClient._fail('Войдите в аккаунт через сервер для синхронизации',401);
      _remote.setToken(jwt);
      _online=true;
      while(true) {
        final rows=await db.query('sync_queue',where:'owner = ?',whereArgs:[uid],orderBy:'seq',limit:1);
        if(rows.isEmpty) break;
        final row=rows.first;
        if(row['conflict']!=null) break;
        final id=row['id'] as String;
        final result=await _remote.post('/sync/change',authorized:true,body:{
          'id':id,'operation_id':row['operation_id'],
          'base_rev':await _revision(db,uid,id),'document':_decodeDoc(row['document']),
        });
        if(result['status']=='conflict') {
          // Keep the entire unsent queue and both versions on the device.
          await db.update('sync_queue',{'conflict':jsonEncode(result)},where:'seq = ? AND owner = ?',whereArgs:[row['seq'],uid]);
          break;
        }
        if(result['status']!='applied') OfflineApiClient._fail('Неизвестный ответ синхронизации',502);
        await db.transaction((tx) async {
          await tx.delete('sync_queue',where:'seq = ? AND owner = ?',whereArgs:[row['seq'],uid]);
          final more=await tx.query('sync_queue',columns:['seq'],where:'owner = ? AND id = ?',whereArgs:[uid,id],limit:1);
          await _applyEnvelope(tx,uid,id,result,replaceLocal:more.isEmpty);
        });
      }
      final snapshot=await _remote.get('/sync/snapshot',authorized:true);
      await db.transaction((tx)=>_mergeSnapshot(tx,uid,snapshot));
      if(refreshCatalog || !wasOnline || _catalogUser!=uid || _catalogAt==null ||
          now.difference(_catalogAt!).inMinutes>=5) {
        final catalog=await _remote.get('/sync/catalog',authorized:true);
        await _mergeCatalog(db,catalog);
        _catalogAt=now;
        _catalogUser=uid;
      }
      await _publish(db,uid);
    } catch(e) {
      if(_unavailable(e)) {
        _online=false;
        await _publish(db,uid,message:'Сервер недоступен. Изменения сохранены на телефоне.');
      } else if(_authRejected(e)) {
        _online=true;
        await _publish(db,uid,needsLogin:true,message:'Для синхронизации войдите в аккаунт заново при доступном сервере.');
      } else {
        await _publish(db,uid,message:'Синхронизация не завершена: $e');
      }
    }
  }

  void _scheduleSync({bool force=false}) {
    if(_backgroundQueued || _session==null) return;
    _backgroundQueued=true;
    unawaited(_serial(() async {
      try { await _sync(force:force); }
      catch (_) {
        _online=false;
        syncStatus.value=const HybridSyncStatus(message:'Не удалось открыть локальную базу');
      } finally { _backgroundQueued=false; }
    }));
  }

  @override
  Future<void> refreshConnection()=>_serial(()=>_sync(force:true));
  Future<void> syncNow()=>_serial(()=>_sync(force:true,refreshCatalog:true));

  Future<void> resolveConflict({required bool keepLocal})=>_serial(() async {
    final db=await _db;
    final uid=await _sessionUser(db,_session);
    if(uid==null) OfflineApiClient._fail('Необходим вход в аккаунт',401);
    final rows=await db.query('sync_queue',where:'owner = ? AND conflict IS NOT NULL',whereArgs:[uid],orderBy:'seq',limit:1);
    if(rows.isEmpty) return;
    final row=rows.first;
    final id=row['id'] as String;
    final conflict=_decodeDoc(row['conflict'])!;
    await db.transaction((tx) async {
      if(keepLocal) {
        final remote=conflict['document'];
        if(remote is! Map || !['profile','diary_entry','recipe_favorites'].contains(remote['type'])) {
          OfflineApiClient._fail('Эту серверную запись нельзя восстановить автоматически',409);
        }
        await _setRevision(tx,uid,id,conflict['rev'] as String?);
        await tx.update('sync_queue',{'conflict':null,'operation_id':OfflineApiClient._random()},where:'seq = ? AND owner = ?',whereArgs:[row['seq'],uid]);
      } else {
        // Explicit user decision: discard pending versions of this document.
        await tx.delete('sync_queue',where:'owner = ? AND id = ?',whereArgs:[uid,id]);
        await _applyEnvelope(tx,uid,id,conflict,replaceLocal:true);
      }
    });
    await _sync(force:true);
  });

  Future<Json> _route(String method,String path,Json body,bool authorized)=>_serial(() async {
    final uri=Uri.parse(path);
    if(method=='POST' && (uri.path=='/auth/register' || uri.path=='/auth/login')) {
      return _signIn(body,uri.path=='/auth/register');
    }
    if(method=='DELETE' && uri.path=='/auth/me') {
      final db=await _db;
      final uid=await _sessionUser(db,_session);
      if(uid==null) OfflineApiClient._fail('Необходим вход в аккаунт',401);
      try {
        await _remote.get('/health').timeout(const Duration(seconds:3));
        final jwt=await _secure.read(key:_remoteKey(uid));
        if(jwt==null) OfflineApiClient._fail('Войдите в аккаунт через сервер',401);
        _remote.setToken(jwt);
        await _remote.delete('/auth/me',authorized:true);
      } catch(e) {
        if(_unavailable(e)) OfflineApiClient._fail('Удаление аккаунта возможно только при подключении к серверу',503);
        rethrow;
      }
      // Clear this account only after the authoritative server confirms deletion.
      await db.transaction((tx) async { await tx.delete('accounts',where:'id = ?',whereArgs:[uid]); });
      try { await _secure.delete(key:_remoteKey(uid)); } catch (_) {
        // The server account and local cache are already deleted.
      }
      return {'status':'deleted'};
    }

    final result=await super._request(method,path,body,authorized);
    final db=await _db;
    final uid=await _sessionUser(db,_session);
    if(uid!=null && method=='GET' && uri.path=='/products/search' && _online &&
        !syncStatus.value.needsLogin && (result['items'] as List).isEmpty) {
      // Online search remains available, but only public results enter the shared cache.
      try {
        final jwt=await _secure.read(key:_remoteKey(uid));
        if(jwt!=null) {
          _remote.setToken(jwt);
          final found=await _remote.get(path,authorized:true);
          await db.transaction((tx) async {
            for(final raw in found['items'] as List) {
              final doc=Map<String,dynamic>.from(raw as Map);
              if(_isPublic(doc)) {
                OfflineApiClient._nutrition(doc);
                await _writeLocal(tx,doc,null);
              }
            }
          });
          return super._request(method,path,body,authorized);
        }
      } catch(e) {
        if(_unavailable(e)) {
          _online=false;
          await _publish(db,uid,message:'Сервер недоступен. Используется сохранённый каталог.');
        }
      }
    }
    if(uid!=null && method!='GET') {
      await _publish(db,uid,message:syncStatus.value.message,needsLogin:syncStatus.value.needsLogin);
      _scheduleSync(force:_online);
    }
    return result;
  });

  @override
  Future<Json> get(String path,{bool authorized=false})=>_route('GET',path,{},authorized);
  @override
  Future<Json> post(String path,{required Json body,bool authorized=false})=>_route('POST',path,body,authorized);
  @override
  Future<Json> put(String path,{required Json body,bool authorized=false})=>_route('PUT',path,body,authorized);
  @override
  Future<Json> delete(String path,{bool authorized=false})=>_route('DELETE',path,{},authorized);
}
