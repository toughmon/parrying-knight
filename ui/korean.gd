class_name Korean
## 이름 뒤에 받침에 맞는 조사를 붙인다.


static func with_object(word: String) -> String:
	return word + ("을" if _has_final(word) else "를")


static func with_subject(word: String) -> String:
	return word + ("이" if _has_final(word) else "가")


static func _has_final(word: String) -> bool:
	var code := word.unicode_at(word.length() - 1) - 0xAC00
	return code >= 0 and code < 11172 and code % 28 != 0
