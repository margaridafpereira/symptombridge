final _memory = <String, String>{};

String? readStore(String key) => _memory[key];

void writeStore(String key, String value) => _memory[key] = value;
