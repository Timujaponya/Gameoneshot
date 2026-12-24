class_name Accounts
extends RefCounted
## Bir hesaba hangi anahtar ve parolayla girilir (V-41). Hesabın adı ilk anahtarının özetidir ve hiç değişmez;
## dünyadaki bütün kayıtlar onu kullanır. Burada yalnızca o ilk hâlinden sapan hesaplar durur, bu yüzden parola
## gelmeden önce açılmış karakterler olduğu gibi çalışır.

## Bir hesabın aynı anda geçerli en çok anahtarı: her bilgisayar parolayla girince kendi anahtarını alır.
const MAX_KEYS := 8
const MIN_PASSWORD := 8
const MAX_PASSWORD_BYTES := 128
## Aynı anda bekleyen en çok parola hesabı; fazlası geri çevrilir.
const MAX_JOBS := 32

class Record:
	## Anahtar özetleri; ilki hesap kodudur.
	var keys: PackedStringArray = []
	var password: PasswordHash


class Job:
	var password := ""
	## Doluysa buna karşı sınanır, boşsa yeni parola hesaplanır.
	var against: PasswordHash
	var rounds := 0
	## Bitince ana iş parçacığında çağrılır: done(bool) ya da done(PasswordHash).
	var done: Callable
	var result: Variant

	func work() -> void:
		result = against.matches(password) if against else PasswordHash.create(password, rounds)


var rounds := 0
var _records: Dictionary[String, Record] = {}
## Anahtar özeti -> hesap; yalnızca _records'takiler.
var _owners: Dictionary[String, String] = {}
var _jobs: Array[Job] = []
var _task := -1
var _decoy: PasswordHash


func _init(balance: Node) -> void:
	rounds = int(balance.num("net.password_rounds"))
	# Parolası olmayan adla deneyen de aynı süreyi bekler.
	_decoy = PasswordHash.new()
	_decoy.salt = Crypto.new().generate_random_bytes(PasswordHash.SALT_SIZE)
	_decoy.rounds = rounds
	_decoy.digest = Crypto.new().generate_random_bytes(32)


## Kayda anahtarın kendisi değil özeti yazılır.
static func digest_of(token: PackedByteArray) -> String:
	if token.is_empty():
		return ""
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	hashing.update(token)
	return hashing.finish().hex_encode()


## Anahtarın hesabı. Tanınmayan anahtar kendi yeni hesabıdır; geçersiz kılınmış olanınki boştur.
func account_of(token: PackedByteArray) -> String:
	var digest := digest_of(token)
	return _owners.get(digest, "" if _records.has(digest) else digest)


func is_revoked(token: PackedByteArray) -> bool:
	return not token.is_empty() and account_of(token).is_empty()


func has_password(account: String) -> bool:
	return _records.has(account) and _records[account].password != null


## Hesaba yeni bir anahtar ekler. Yer yoksa hesap kodundan sonraki en eskisi düşer.
func issue_key(account: String) -> PackedByteArray:
	var token := Crypto.new().generate_random_bytes(NetCodec.TOKEN_SIZE)
	var record := _record_of(account)
	if record.keys.size() >= MAX_KEYS:
		_owners.erase(record.keys[1])
		record.keys.remove_at(1)
	record.keys.append(digest_of(token))
	_owners[digest_of(token)] = account
	return token


## Yalnızca bu anahtar geçerli kalır; anahtar hesabın değilse false.
func keep_only(account: String, token: PackedByteArray) -> bool:
	if token.is_empty() or account_of(token) != account:
		return false
	var record := _record_of(account)
	for digest in record.keys:
		_owners.erase(digest)
	record.keys = [digest_of(token)]
	_owners[digest_of(token)] = account
	return true


static func is_good_password(password: String) -> bool:
	return password.length() >= MIN_PASSWORD and password.to_utf8_buffer().size() <= MAX_PASSWORD_BYTES


## Parolayı arka planda sınar; done(bool). account boşsa ya da parolası yoksa sonuç aynı sürede false olur. Sıra doluysa false.
func check_password(account: String, password: String, done: Callable) -> bool:
	var job := Job.new()
	job.password = password
	job.against = _records[account].password if has_password(account) else _decoy
	job.done = done
	return _queue(job)


## Parolayı arka planda hesaplayıp hesaba yazar, sonra done() çağırır.
func set_password(account: String, password: String, done: Callable) -> bool:
	var job := Job.new()
	job.password = password
	job.rounds = rounds
	job.done = func(made: PasswordHash) -> void:
		_record_of(account).password = made
		done.call()
	return _queue(job)


## Biten hesabın sonucunu bildirir, sıradakini başlatır. Her sunucu adımında çağrılır.
func poll() -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var job: Job = _jobs.pop_front()
		job.done.call(job.result)
	if _task < 0 and not _jobs.is_empty():
		_task = WorkerThreadPool.add_task(_jobs[0].work, false, "parola")


## Süren hesabın bitmesini bekler; sonucu kullanılmaz.
func close() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_jobs.clear()


func to_data() -> Dictionary:
	var rows := {}
	for account in _records:
		var record := _records[account]
		rows[account] = {"keys": Array(record.keys), "password": record.password.to_data() if record.password else []}
	return rows


func apply_data(rows: Dictionary) -> void:
	for account: String in rows:
		var record := Record.new()
		record.keys = PackedStringArray(rows[account].keys)
		if not rows[account].password.is_empty():
			record.password = PasswordHash.from_data(rows[account].password)
		_records[account] = record
		for digest in record.keys:
			_owners[digest] = account


func _queue(job: Job) -> bool:
	if _jobs.size() >= MAX_JOBS:
		return false
	_jobs.append(job)
	return true


func _record_of(account: String) -> Record:
	if not _records.has(account):
		var record := Record.new()
		record.keys = [account]
		_records[account] = record
		_owners[account] = account
	return _records[account]
