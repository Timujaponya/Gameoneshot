class_name ServerPin
extends RefCounted
## İstemcinin bir sunucu hakkında bildiği: daha önce gördüğü sertifika ya da adresle birlikte yazılan sunucu kodu.

## Bilinen sertifika; ilk bağlanışta boş.
var text := ""
## Kullanıcının yazdığı kod; boşsa ilk görülen sertifikaya güvenilir.
var code := ""
## Sunucunun önerdiği öteki kapıya ulaşılamadı; bundan sonra yazılan kapıda kalınır.
var is_staying := false


func _init(known_text: String = "", wanted_code: String = "") -> void:
	text = known_text
	code = wanted_code
	# Yazılan kod eskiden bilinenden üstündür: sunucu yeniden kurulmuş olabilir.
	if code and text and ServerKey.code_of(text) != code:
		text = ""


## Yazılan kodu tek biçime getirir; yanlış yazılmışsa boş.
static func clean_code(typed: String) -> String:
	var raw := AccountCode.read(typed)
	return AccountCode.write(raw) if not raw.is_empty() else ""


func accepts(offered: String) -> bool:
	return ServerKey.code_of(offered) == code if code else not ServerKey.code_of(offered).is_empty()
