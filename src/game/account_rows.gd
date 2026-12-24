class_name AccountRows
extends RefCounted
## K ekranındaki hesap bölümü (V-41): hesap kodu, parola ve sunucuyu kuranın gördüğü sunucu kodu.

## Parola koymak ve kodu yenilemek isteği; sonuç show_result ile döner.
signal password_chosen(password: String)
signal renewal_asked

var code := ""
## Yalnızca sunucuyu bu pencerede kuran için doludur.
var server_code := ""

var _result := ""
var _is_sure := false


func show_in(column: Control, refresh: Callable) -> void:
	UiKit.heading(column, "Hesap kodun")
	UiKit.row_label(column, code, UiKit.TITLE).theme_type_variation = &"Strong"
	UiKit.row_label(column, "Bu dünyadaki karakterine başka bilgisayardan bu kodla girersin. Kimseye verme: bilen karakterine girer.", UiKit.WARN)
	var line := UiKit.row(column)
	UiKit.button(line, "Kopyala", func() -> void: DisplayServer.clipboard_set(code))
	UiKit.button(line, "Eminim, yenile" if _is_sure else "Kodu yenile", func() -> void:
		if _is_sure:
			_is_sure = false
			renewal_asked.emit()
		else:
			_is_sure = true
			_result = "Yenilersen eski kod ve öteki bilgisayarlardaki girişler geçersiz olur. Parolan değişmez."
			refresh.call())
	UiKit.heading(column, "Parola")
	UiKit.hint(column, "Parola koyarsan kod yerine adın ve parolanla da girersin.")
	line = UiKit.row(column)
	var first := _box(line, "Parola")
	var second := _box(line, "Bir daha")
	var choose := func() -> void:
		if first.text != second.text:
			_result = "İki yazdığın aynı değil."
		elif not Accounts.is_good_password(first.text):
			_result = "Parola en az %d karakter olmalı." % Accounts.MIN_PASSWORD
		else:
			_result = "Parola kaydediliyor..."
			password_chosen.emit(first.text)
		refresh.call()
	second.text_submitted.connect(func(_text: String) -> void: choose.call())
	UiKit.button(line, "Parolayı koy", choose)
	if server_code:
		UiKit.heading(column, "Sunucunun kodu")
		UiKit.row_label(column, server_code, UiKit.TITLE).theme_type_variation = &"Strong"
		UiKit.hint(column, "Arkadaşın adresi adres#kod diye yazarsa yalnızca senin sunucuna bağlanır.")
		line = UiKit.row(column)
		UiKit.button(line, "Kopyala", func() -> void: DisplayServer.clipboard_set(server_code))
	if _result:
		UiKit.row_label(column, _result, UiKit.WARN)


func show_result(what: NetMessages.Secured) -> void:
	_result = {
		NetMessages.Secured.PASSWORD_SET: "Parolan kaydedildi.",
		NetMessages.Secured.BAD_PASSWORD: "Sunucu bu parolayı kabul etmedi: çok kısa ya da çok uzun.",
		NetMessages.Secured.BUSY: "Sunucu şu an yoğun. Birazdan yeniden dene.",
		NetMessages.Secured.RENEWED: "Kodun yenilendi. Eskisini yazdıysan yenisiyle değiştir.",
	}.get(what, "")


## Bölüm kapanınca yarım kalan onay ve ileti unutulur.
func forget() -> void:
	_result = ""
	_is_sure = false


func _box(line: Control, hint: String) -> LineEdit:
	var box := LineEdit.new()
	box.secret = true
	box.placeholder_text = hint
	box.max_length = 64
	box.custom_minimum_size.x = 170
	line.add_child(box)
	return box
