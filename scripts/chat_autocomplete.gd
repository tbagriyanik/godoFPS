extends RefCounted

const TURKISH_WORDS := [
	"evet", "evde", "evden", "evim", "evimiz", "evler", "evlerin",
	"merhaba", "nasılsın", "iyiyim", "teşekkürler", "lütfen", "neden",
	"nasıl", "nerede", "bugün", "yarın", "yardım", "istiyorum", "gideceğim",
]
const ENGLISH_WORDS := [
	"yes", "yesterday", "yellow", "hello", "help", "please", "thanks",
	"thank", "what", "where", "when", "why", "how", "good", "could",
	"can", "would", "home",
]

static func word_completions(text: String, language: String) -> Array[String]:
	# AI sohbetlerinde otomatik tamamlama devre dışı bırakıldı.
	return []

static func apply_word_completion(text: String, completion: String) -> String:
	var last_space := text.rfind(" ")
	return text.substr(0, last_space + 1) + completion
