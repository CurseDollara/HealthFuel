import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import 'api_client.dart';
import 'registration_password.dart';

part 'hybrid_api_client.dart';

typedef Json = Map<String, dynamic>;

/// Implements the existing repository contract against a private SQLite DB.
/// The server mode remains unchanged; no network calls are made here.
class OfflineApiClient extends ApiClient {
  OfflineApiClient({this.databasePath, this.catalogLoader, this.passwordIterations = 600000});
  final String? databasePath;
  final Future<String> Function()? catalogLoader;
  final int passwordIterations;
  Future<Database>? _opening;
  String? _session;
  static const metrics = ['calories', 'protein', 'fat', 'carbs'];
  static const meals = ['Завтрак', 'Обед', 'Ужин', 'Перекус'];

  @override
  bool get isOffline => true;
  @override
  bool get usesLocalSession => true;
  @override
  String get sessionPrefix => 'offline_';
  @override
  void setToken(String? token) => _session = token;

  // Separate SQLite namespace from the CouchDB/HTTP account system.
  Future<Database> get _db => _opening ??= _open();
  String get _databaseName => 'healthfuel_offline_v1.db';

  Future<Database> _open() async {
    final raw = await (catalogLoader?.call() ?? rootBundle.loadString('offline_catalog.json'));
    final catalog = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    final products = catalog['products'] as List;
    final recipes = catalog['recipes'] as List;
    final stamp = catalog['exported_at'] as String?;
    if (catalog['format'] != 1 || stamp == null || recipes.isEmpty || products.isEmpty) {
      throw const ApiException(statusCode: 503,
        message: 'Автономный каталог не подготовлен. Выполните экспорт на компьютере перед сборкой APK.');
    }
    final path = databasePath ?? '${await getDatabasesPath()}/$_databaseName';
    final db = await openDatabase(path, version: 1, onConfigure: (db) async {
      await db.execute('PRAGMA foreign_keys = ON');
    }, onCreate: (db, version) async {
      await db.execute('CREATE TABLE accounts (id TEXT PRIMARY KEY, email TEXT NOT NULL UNIQUE, salt TEXT NOT NULL, password_hash TEXT NOT NULL, iterations INTEGER NOT NULL, session_hash TEXT UNIQUE, session_expires INTEGER)');
      await db.execute('CREATE TABLE documents (id TEXT PRIMARY KEY, kind TEXT NOT NULL, owner TEXT REFERENCES accounts(id) ON DELETE CASCADE, body TEXT NOT NULL)');
      await db.execute('CREATE INDEX document_kind_owner ON documents(kind, owner)');
      await db.execute('CREATE TABLE metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
    });
    try {
      await db.transaction((tx) async {
        final known = await tx.query('metadata', where: 'key = ?', whereArgs: ['catalog_stamp']);
        if (known.isNotEmpty && known.first['value'] == stamp) return;
        final batch = tx.batch();
        batch.delete('documents', where: 'owner IS NULL');
        for (final rawDoc in [...products, ...recipes]) {
          final doc = Map<String, dynamic>.from(rawDoc as Map);
          final type = doc['type'];
          if ((type != 'product' && type != 'recipe') || doc['user_id'] != null ||
              doc['source'] == 'user' || doc['source'] == 'manual' ||
              (doc['_id'] as String).contains(':user:')) {
            throw const ApiException(statusCode: 422, message: 'Некорректный публичный каталог');
          }
          // The exporter emits only public, normalized, allow-listed fields.
          _nutrition(doc);
          if (type == 'recipe' && doc['nutrition_basis'] != 'per_100g') {
            throw const ApiException(statusCode: 422, message: 'КБЖУ каталога должны быть на 100 г');
          }
          batch.insert('documents', {'id':doc['_id'], 'kind':type, 'owner':null, 'body':jsonEncode(doc)},
            conflictAlgorithm: ConflictAlgorithm.replace);
        }
        batch.insert('metadata', {'key':'catalog_stamp','value':stamp}, conflictAlgorithm: ConflictAlgorithm.replace);
        await batch.commit(noResult: true);
      });
      return db;
    } catch (_) {
      await db.close();
      rethrow;
    }
  }

  static String _now() => DateTime.now().toUtc().toIso8601String();
  static String _date(DateTime value) => DateTime(value.year, value.month, value.day).toIso8601String().substring(0, 10);
  static int _seconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;
  static String _random([int length = 24]) {
    final random = Random.secure();
    return base64UrlEncode(List<int>.generate(length, (_) => random.nextInt(256))).replaceAll('=', '');
  }
  static Future<String> _digest(String token) async =>
      base64Encode((await Sha256().hash(utf8.encode(token))).bytes);
  static Future<String> _passwordHash(String password, String salt, int iterations) async {
    // Keep the expensive salted PBKDF2 calculation off the UI isolate.
    return Isolate.run(() async {
      final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256);
      final key = await kdf.deriveKeyFromPassword(password: password, nonce: base64Url.decode(base64Url.normalize(salt)));
      return base64Encode(await key.extractBytes());
    });
  }
  static bool _constantEquals(String left, String right) {
    if (left.length != right.length) return false;
    var difference = 0;
    for (var i = 0; i < left.length; i++) { difference |= left.codeUnitAt(i) ^ right.codeUnitAt(i); }
    return difference == 0;
  }
  static Never _fail(String text, [int code = 400]) => throw ApiException(statusCode: code, message: text);
  static String _string(Json body, String key, {int limit = 255, bool empty = false}) {
    final raw = body[key];
    if (raw is! String || raw.trim().length > limit || (!empty && raw.trim().isEmpty)) {
      _fail('Проверьте поле: $key', 422);
    }
    return raw.trim();
  }
  static double _number(Json body, String key, {double min = 0, double? max}) {
    final n = body[key];
    if (n is! num || !n.isFinite || n < min || (max != null && n > max)) _fail('Проверьте число: $key', 422);
    return n.toDouble();
  }
  static double _round(double value, [int digits = 2]) => double.parse(value.toStringAsFixed(digits));
  static Json _nutrition(Json body) => {for (final k in metrics) k: _number(body, k)};
  static List<String> _strings(dynamic value) => value is List
      ? value.whereType<String>().map((v) => v.trim()).where((v) => v.isNotEmpty).toList() : [];
  static String _normalize(String value) => value.trim().toLowerCase().replaceAll('ё', 'е');
  static String _meal(Json body) {
    final meal = _string(body, 'meal_type');
    if (!meals.contains(meal)) _fail('Неверный приём пищи', 422);
    return meal;
  }
  static String _validDate(String? value) {
    if (value == null || value.isEmpty) return _date(DateTime.now());
    final parsed = DateTime.tryParse(value);
    if (parsed == null || _date(parsed) != value) _fail('Некорректная дата', 422);
    return value;
  }

  Future<String?> _sessionUser(DatabaseExecutor db, String? token) async {
    if (token == null || token.isEmpty) return null;
    final accounts = await db.query('accounts', columns: ['id'],
      where: 'session_hash = ? AND session_expires > ?', whereArgs: [await _digest(token), _seconds()], limit: 1);
    return accounts.isEmpty ? null : accounts.first['id'] as String;
  }
  @override
  Future<bool> validateLocalSession(String token) async => (await _sessionUser(await _db, token)) != null;
  @override
  Future<void> revokeLocalSession(String token) async {
    final db = await _db;
    await db.update('accounts', {'session_hash':null,'session_expires':null},
      where:'session_hash = ?', whereArgs:[await _digest(token)]);
  }

  Future<Json> _auth(Database db, Json body, bool register) async {
    final email = _string(body, 'email').toLowerCase();
    final password = body['password'];
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) _fail('Некорректный email');
    if (password is! String || password.isEmpty || password.length > 128) _fail('Некорректный пароль');
    final rows = await db.query('accounts', where:'email = ?', whereArgs:[email], limit:1);
    final token = _random(32);
    final sessionHash = await _digest(token);
    final expiry = _seconds() + 7 * 24 * 60 * 60;
    String uid;
    if (register) {
      if (rows.isNotEmpty) _fail('Пользователь с таким email уже существует');
      final passwordError = validateRegistrationPassword(password);
      if (passwordError != null) _fail(passwordError);
      uid = _random();
      final salt = _random(24);
      final hash = await _passwordHash(password, salt, passwordIterations);
      try {
        await db.insert('accounts', {'id':uid,'email':email,'salt':salt,'password_hash':hash,
          'iterations':passwordIterations,'session_hash':sessionHash,'session_expires':expiry});
      } on DatabaseException catch (_) {
        _fail('Не удалось создать аккаунт. Проверьте email.');
      }
    } else {
      if (rows.isEmpty) _fail('Пользователь с таким email не найден', 404);
      final row = rows.first;
      final hash = await _passwordHash(password,row['salt'] as String,row['iterations'] as int);
      if (!_constantEquals(hash,row['password_hash'] as String)) _fail('Неверный пароль',401);
      uid = row['id'] as String;
      await db.update('accounts', {'session_hash':sessionHash,'session_expires':expiry},where:'id = ?',whereArgs:[uid]);
    }
    return {'access_token':token,'token_type':'bearer','user_id':uid};
  }

  Future<Json?> _doc(DatabaseExecutor db, String id, String uid, {String? type}) async {
    final rows = await db.query('documents', columns:['body'], where:'id = ? AND (owner = ? OR owner IS NULL)',
      whereArgs:[id,uid],limit:1);
    if (rows.isEmpty) return null;
    final doc = Map<String,dynamic>.from(jsonDecode(rows.first['body'] as String) as Map);
    return type == null || doc['type'] == type ? doc : null;
  }
  Future<List<Json>> _docs(DatabaseExecutor db, String type, String uid, {bool includePublic = true}) async {
    final rows = await db.query('documents', columns:['body'],
      where:includePublic ? 'kind = ? AND (owner = ? OR owner IS NULL)' : 'kind = ? AND owner = ?',
      whereArgs:[type,uid]);
    return [for (final row in rows) Map<String,dynamic>.from(jsonDecode(row['body'] as String) as Map)];
  }
  Future<void> _recordChange(DatabaseExecutor tx, String id, String uid, Json? doc) async {}

  Future<void> _writeLocal(DatabaseExecutor tx, Json doc, String? uid) async {
    final id = doc['_id'] as String;
    final previous = await tx.query('documents', columns: ['owner'], where: 'id = ?', whereArgs: [id]);
    if (previous.isNotEmpty && previous.first['owner'] != uid) {
      _fail('Конфликт принадлежности локального документа', 409);
    }
    await tx.insert('documents', {'id':id,'kind':doc['type'],'owner':uid,'body':jsonEncode(doc)},
      conflictAlgorithm:ConflictAlgorithm.replace);
  }

  Future<void> _save(DatabaseExecutor db, Json doc, String uid) async {
    Future<void> write(DatabaseExecutor tx) async {
      await _writeLocal(tx, doc, uid);
      await _recordChange(tx, doc['_id'] as String, uid, doc);
    }
    if (db is Database) {
      await db.transaction((tx) => write(tx));
    } else {
      await write(db);
    }
  }

  Future<void> _removeEntry(Database db, String id, String uid) async {
    await db.transaction((tx) async {
      await tx.delete('documents', where:'id = ? AND owner = ?', whereArgs:[id,uid]);
      await _recordChange(tx,id,uid,null);
    });
  }

  @override
  Future<Map<String,dynamic>> get(String path,{bool authorized=false}) => _request('GET',path,{},authorized);
  @override
  Future<Map<String,dynamic>> post(String path,{required Map<String,dynamic> body,bool authorized=false}) =>
    _request('POST',path,body,authorized);
  @override
  Future<Map<String,dynamic>> put(String path,{required Map<String,dynamic> body,bool authorized=false}) =>
    _request('PUT',path,body,authorized);
  @override
  Future<Map<String,dynamic>> delete(String path,{bool authorized=false}) => _request('DELETE',path,{},authorized);

  Future<Json> _request(String method,String path,Json body,bool authorized) async {
    final db = await _db;
    final uri = Uri.parse(path);
    final p = uri.pathSegments;
    final q = uri.queryParameters;
    if (method == 'GET' && p.length == 1 && p[0] == 'health') return {'status':'ok','service':'HealthFuel offline'};
    if (method == 'POST' && p.length == 2 && p[0] == 'auth' && (p[1] == 'register' || p[1] == 'login')) {
      return _auth(db,body,p[1]=='register');
    }
    if (!authorized) _fail('Необходим вход в аккаунт',401);
    final uid = await _sessionUser(db,_session);
    if (uid == null) _fail('Необходим вход в аккаунт',401);

    if (p.length == 2 && p[0]=='auth' && p[1]=='me' && method=='DELETE') {
      // Foreign-key cascade removes all and only this account's private rows.
      await db.transaction((tx) async { await tx.delete('accounts',where:'id = ?',whereArgs:[uid]); });
      _session = null;
      return {'status':'deleted'};
    }
    if (p.length == 2 && p[0]=='profile' && p[1]=='me') {
      if (method=='GET') {
        return await _doc(db,'profile:$uid',uid,type:'profile') ?? _fail('Профиль ещё не заполнен',404);
      }
      if (method=='PUT') return _profile(db,body,uid);
    }
    if (p.isNotEmpty && p[0]=='products') {
      if (method=='POST' && p.length==1) return _createProduct(db,body,uid);
      if (method=='GET' && p.length==2 && p[1]=='search') return _products(db,q['query'] ?? '',uid);
    }
    if (p.isNotEmpty && p[0]=='recipes') {
      if (method=='GET' && p.length==1) return _recipes(db,q,uid);
      if (method=='POST' && p.length==1) return _createRecipe(db,body,uid);
      if (p.length==3 && p[1]=='favorites' && (method=='PUT' || method=='DELETE')) {
        return _favorite(db,p[2],uid,method=='PUT');
      }
      if (method=='GET' && p.length==2) {
        final id = p[1].startsWith('recipe:') ? p[1] : 'recipe:${p[1]}';
        final r = await _doc(db,id,uid,type:'recipe');
        if (r==null) _fail('Рецепт не найден',404);
        return {...r,'is_favorite':(await _favoriteIds(db,uid)).contains(id)};
      }
    }
    if (p.isNotEmpty && p[0]=='diary') {
      if (method=='GET' && p.length==1) {
        final date = _validDate(q['date']);
        final entries = (await _docs(db,'diary_entry',uid,includePublic:false)).where((e)=>e['date']==date).toList();
        entries.sort((a,b)=>(a['created_at'] as String? ?? '').compareTo(b['created_at'] as String? ?? ''));
        return {'date':date,'entries':entries,'totals':_totals(entries)};
      }
      if (method=='GET' && p.length==2 && p[1]=='summary') return _summary(db,q,uid);
      if (method=='POST' && p.length==2 && p[1]=='entries') return _addEntry(db,body,uid);
      if (p.length==3 && p[1]=='entries') {
        final entry = await _doc(db,p[2],uid,type:'diary_entry');
        if (entry==null || entry['user_id']!=uid) _fail('Запись дневника не найдена',404);
        if (method=='DELETE') {
          await _removeEntry(db,p[2],uid);
          return {'status':'deleted','id':p[2]};
        }
        if (method=='PUT') {
          entry['meal_type']=_meal(body);
          if (entry['unit'] != 'portion' && body.containsKey('amount')) entry['amount']=_number(body,'amount',min:0.000001,max:10000);
          entry['updated_at']=_now();
          _entryTotals(entry);
          await _save(db,entry,uid);
          return entry;
        }
      }
    }
    _fail('Операция недоступна в автономном режиме',404);
  }

  Future<Json> _profile(Database db,Json body,String uid) async {
    final name = _string(body,'name',limit:100);
    final gender = _string(body,'gender');
    final activity = _string(body,'activity_level');
    final goal = _string(body,'goal');
    final coefficients = {'Сидячий':1.2,'Умеренный':1.55,'Высокий':1.725};
    if (!['Мужской','Женский'].contains(gender) || !coefficients.containsKey(activity) ||
        !['Похудение','Поддержание веса','Набор массы'].contains(goal)) _fail('Проверьте параметры профиля',422);
    final age = _number(body,'age',min:1,max:120).toInt();
    final height = _number(body,'height',min:100,max:250);
    final weight = _number(body,'weight',min:30,max:300);
    final target = body['target_weight']==null ? null : _number(body,'target_weight',min:30,max:300);
    final old = await _doc(db,'profile:$uid',uid,type:'profile');
    final history = List<dynamic>.from(old?['weight_history'] as List? ?? []);
    if (history.isEmpty || (history.last as Map)['weight'] != weight) {
      history.add({'weight':weight,'measured_at':_now()});
    }
    // Same non-prescriptive adult estimates as the existing backend.
    final base = (10*weight+6.25*height-5*age+(gender=='Мужской'?5:-161)).toDouble();
    final double? bmr = age>=18 && base>0 ? base : null;
    final double? energy = bmr==null ? null : bmr*coefficients[activity]!;
    final result = <String,dynamic>{
      '_id':'profile:$uid','type':'profile','user_id':uid,'name':name,'gender':gender,'age':age,
      'height':height,'weight':weight,'target_weight':target,'activity_level':activity,'goal':goal,
      'allergens':_strings(body['allergens']),'bmr':bmr==null?null:_round(bmr),
      'daily_calories':energy==null?null:_round(energy),
      'protein_estimate':energy==null?null:_round(energy*.20/4,1),
      'fat_estimate':energy==null?null:_round(energy*.30/9,1),
      'carbs_estimate':energy==null?null:_round(energy*.50/4,1),
      'weight_history':history,'created_at':old?['created_at']??_now(),'updated_at':_now(),
    };
    for (final key in ['protein','fat','carbs']) {
      final field='${key}_reference';
      result[field]=age<18 || body[field]==null ? null : _number(body,field,min:0.000001,max:10000);
      result['${key}_effective_reference'] = result[field] ?? result['${key}_estimate'];
      result['${key}_reference_source'] = result[field] != null ? 'manual' :
        (result['${key}_estimate'] != null ? 'automatic' : null);
    }
    await _save(db,result,uid);
    return result;
  }

  // Heuristic hints only. Imported recipes use the backend-provided allergens.
  static List<String> _possibleAllergens(List<String> lines) {
    final text=_normalize(lines.join(' '));
    final keywords={
      'Молоко':['молок','молоч','сливк','творог','творож','сыр','йогурт','кефир','сметан','сыворотк','сливочное масло'],
      'Яйца':['яйц','яиц','яичн','меланж'],
      'Орехи':['орех','миндал','фундук','кешью','фисташ','пекан','макадами'],
      'Арахис':['арахис'],'Рыба':['рыб','лосос','семг','тунец','тунца','треск','форел','анчоус','сардин','скумбри','сельд','селед'],
      'Соя':['соя','соев','тофу','темпе'],'Глютен':['пшен','ячмен','рожь','ржан','манная круп','булгур','кускус','глютен'],
      'Кунжут':['кунжут','тахин'],'Ракообразные':['кревет','краб','омар','лангуст'],
      'Моллюски':['мид','устриц','кальмар','осьминог','моллюск']
    };
    return [for(final entry in keywords.entries) if(entry.value.any(text.contains)) entry.key];
  }

  Future<Json> _createProduct(Database db,Json body,String uid) async {
    final name=_string(body,'name',limit:100);
    final doc={'_id':'product:user:$uid:${_random()}','type':'product','source':'manual','user_id':uid,
      'name':name,'brand':'',..._nutrition(body),'allergens':_possibleAllergens([name]),'trace_allergens':<String>[],
      'created_at':_now()};
    await _save(db,doc,uid);
    return doc;
  }
  Future<Json> _products(Database db,String query,String uid) async {
    final normalized=_normalize(query);
    if (normalized.isEmpty) return {'items':<Json>[],'source':'local'};
    final terms=normalized.split(RegExp(r'\s+'));
    final items=(await _docs(db,'product',uid)).where((d) {
      final text=_normalize('${d['name']} ${d['brand']??''}');
      return terms.every(text.contains);
    }).toList();
    items.sort((a,b)=>_compareNames(a,b,normalized));
    return {'items':items.take(100).toList(),'source':'offline_catalog'};
  }
  static int _compareNames(Json a,Json b,String query) {
    int rank(Json item) {
      final name=_normalize(item['name'] as String);
      if (name==query) return 0;
      if (name.startsWith(query)) return 1;
      if (name.contains(query)) return 2;
      return 3;
    }
    final diff=rank(a).compareTo(rank(b));
    if(diff!=0) return diff;
    final name=_normalize(a['name'] as String).compareTo(_normalize(b['name'] as String));
    return name!=0 ? name : (a['_id'] as String).compareTo(b['_id'] as String);
  }
  Future<Set<String>> _favoriteIds(DatabaseExecutor db,String uid) async {
    final doc=await _doc(db,'recipe_favorites:$uid',uid,type:'recipe_favorites');
    return _strings(doc?['recipe_ids']).toSet();
  }
  Future<Json> _favorite(Database db,String id,String uid,bool add) async {
    return db.transaction((tx) async {
      if(add && await _doc(tx,id,uid,type:'recipe')==null) _fail('Рецепт не найден',404);
      final ids=await _favoriteIds(tx,uid);
      if(add) {ids.add(id);} else {ids.remove(id);}
      await _save(tx,{'_id':'recipe_favorites:$uid','type':'recipe_favorites','user_id':uid,'recipe_ids':ids.toList()},uid);
      return {'is_favorite':add};
    });
  }
  Future<Json> _recipes(Database db,Map<String,String> q,String uid) async {
    final query=_normalize(q['query']??'');
    final terms=query.isEmpty?<String>[]:query.split(RegExp(r'\s+')).map((v)=>v=='овсянка'?'овсян':v).toList();
    final category=q['category']??'';
    final favorites=await _favoriteIds(db,uid);
    final only=q['favorites_only']=='true';
    final items=(await _docs(db,'recipe',uid)).where((d) {
      if(only && !favorites.contains(d['_id'])) return false;
      if(category.isNotEmpty && category!='Все' && d['category']!=category) return false;
      final text=_normalize('${d['name']} ${d['description']??''} ${d['category']??''} ${_strings(d['ingredients']).join(' ')}');
      return terms.every(text.contains);
    }).toList();
    items.sort((a,b)=>_compareNames(a,b,query));
    final limit=(int.tryParse(q['limit']??'')??20).clamp(1,100).toInt();
    final offset=(int.tryParse(q['offset']??'')??0).clamp(0,items.length).toInt();
    final end=min(offset+limit,items.length);
    return {'items':[for(final r in items.sublist(offset,end)) {...r,'is_favorite':favorites.contains(r['_id'])}],
      'count':items.length,'limit':limit,'offset':offset,'next_offset':end<items.length?end:null,'has_more':end<items.length};
  }
  Future<Json> _createRecipe(Database db,Json body,String uid) async {
    final name=_string(body,'name',limit:120);
    final category=_string(body,'category');
    if(!meals.contains(category)) _fail('Неверная категория',422);
    final ingredients=_strings(body['ingredients']), steps=_strings(body['steps']);
    if(ingredients.isEmpty || steps.isEmpty) _fail('Добавьте состав и приготовление',422);
    final rid=_random();
    final doc={'_id':'recipe:user:$uid:$rid','recipe_id':rid,'type':'recipe','source':'user','user_id':uid,
      'name':name,'description':_string(body,'description',empty:true,limit:500),'category':category,
      'prep_minutes':_number(body,'prep_minutes',min:0,max:1440).toInt(),'servings':_number(body,'servings',min:1,max:20).toInt(),
      ..._nutrition(body),'nutrition_basis':'per_100g','nutrition_estimated':false,
      'ingredients':ingredients,'steps':steps,'possible_allergens':_possibleAllergens(ingredients),
      'source_name':'Пользовательский рецепт','source_url':'','source_license':'','created_at':_now()};
    await _save(db,doc,uid);
    return {...doc,'is_favorite':false};
  }

  static void _entryTotals(Json entry) {
    final multiplier=(entry['amount'] as num).toDouble()/(entry['unit']=='portion'?1:100);
    for(final key in metrics) {
      entry['total_$key']=_round((entry[key] as num).toDouble()*multiplier);
    }
  }
  static Json _totals(Iterable<Json> entries) => {
    for(final key in metrics) key:_round(entries.fold<double>(0,(sum,e)=>sum+(e['total_$key'] as num).toDouble()))
  };
  Future<Json> _addEntry(Database db,Json body,String uid) async {
    final amount=_number(body,'amount',min:0.000001,max:10000);
    final doc=<String,dynamic>{'_id':'diary:${_random()}','type':'diary_entry','user_id':uid,
      'date':_validDate(body['date'] as String?),'meal_type':_meal(body),'product_name':_string(body,'product_name'),
      'amount':amount,'unit':'g',..._nutrition(body),'created_at':_now()};
    final rid=body['recipe_id'];
    if(rid is String && rid.isNotEmpty) {
      final recipe=await _doc(db,rid,uid,type:'recipe');
      if(recipe==null) _fail('Рецепт не найден',404);
      doc.addAll({'recipe_id':rid,'product_name':recipe['name'],..._nutrition(recipe),
        'nutrition_estimated':recipe['nutrition_estimated']==true,'nutrition_inconsistent':recipe['nutrition_inconsistent']==true,
        'assumed_serving_weight_g':recipe['assumed_serving_weight_g']});
    }
    _entryTotals(doc);
    await _save(db,doc,uid);
    return doc;
  }
  Future<Json> _summary(Database db,Map<String,String> q,String uid) async {
    final end=_validDate(q['end']);
    final days=(int.tryParse(q['days']??'')??7).clamp(1,31).toInt();
    final date=DateTime.parse(end);
    final entries=await _docs(db,'diary_entry',uid,includePublic:false);
    final collected=<Json>[], rows=<Json>[];
    var logged=0;
    for(var i=days-1;i>=0;i--) {
      final current=_date(DateTime(date.year,date.month,date.day-i));
      final found=entries.where((e)=>e['date']==current).toList();
      if(found.isNotEmpty) logged++;
      collected.addAll(found);
      rows.add({'date':current,'entry_count':found.length,..._totals(found)});
    }
    final totals=_totals(collected);
    return {'start':rows.first['date'],'end':end,'days':rows,'logged_days':logged,'totals':totals,
      'average_logged_day':{for(final key in metrics) key:logged==0?null:_round((totals[key] as num).toDouble()/logged)}};
  }
}
