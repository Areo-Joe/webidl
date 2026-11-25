///|
test "toJSON takes no arguments, including optional and variadic arguments" {
  for
    (member_, expected) in [
      ("object toJSON();", true),
      ("object _toJSON();", true),
      ("object toJSON(long value);", false),
      ("object toJSON(optional long value);", false),
      ("object toJSON(long... values);", false),
      ("[Default] object toJSON(optional long value);", false),
      ("object serialize(long value);", true),
    ] {
    assert_eq(
      check_source("[Exposed=*] interface A { " + member_ + " };"),
      expected,
    )
  }
  assert_false(
    check_source(
      "[Exposed=*] interface A {}; partial interface A { object toJSON(long value); };",
    ),
  )
}

///|
test "toJSON returns a Web IDL JSON type" {
  let definitions = "enum Color { \"red\" }; typedef [Clamp] long Count; callback interface Handler { undefined run(); };"
  for
    (type_, expected) in [
      ("unrestricted double", true),
      ("boolean", true),
      ("object", true),
      ("USVString?", true),
      ("Color", true),
      ("Count", true),
      ("sequence<(long or DOMString)>", true),
      ("record<DOMString, sequence<long?>>", true),
      ("bigint", false),
      ("symbol", false),
      ("undefined", false),
      ("any", false),
      ("Promise<object>", false),
      ("ArrayBuffer", false),
      ("Missing", false),
      ("Handler", false),
      ("record<DOMString, sequence<bigint>>", false),
      ("(long or symbol)", false),
    ] {
    assert_eq(
      check_source(
        definitions + "[Exposed=*] interface A { " + type_ + " toJSON(); };",
      ),
      expected,
    )
  }
}

///|
test "toJSON dictionary return types include required, partial, and inherited members" {
  let operation = "[Exposed=*] interface A { Result toJSON(); };"
  for
    (definitions, expected) in [
      (
        "dictionary Leaf { DOMString value; }; dictionary Base { Leaf first; }; dictionary Result : Base { required Leaf second; }; partial dictionary Result { sequence<Leaf> values; };",
        true,
      ),
      ("dictionary Result { required symbol value; };", false),
      (
        "dictionary Result {}; partial dictionary Result { bigint value; };", false,
      ),
      (
        "dictionary Base { Promise<long> value; }; dictionary Result : Base {};",
        false,
      ),
      (
        "dictionary Base {}; partial dictionary Base { bigint value; }; dictionary Result : Base {};",
        false,
      ),
      ("dictionary Result { sequence<Result> values; };", false),
      ("typedef sequence<Result> Result;", false),
    ] {
    assert_eq(check_source(definitions + operation), expected)
  }
}

///|
test "toJSON interface return types have a declared or inherited toJSON operation" {
  let operation = "[Exposed=*] interface A { Result toJSON(); };"
  for
    (definitions, expected) in [
      ("[Exposed=*] interface Result { DOMString toJSON(); };", true),
      ("[Exposed=*] interface Result { Result toJSON(); };", true),
      (
        "[Exposed=*] interface Base {}; partial interface Base { object toJSON(); }; [Exposed=*] interface Result : Base {};",
        true,
      ),
      (
        "interface mixin Serializer { object toJSON(); }; [Exposed=*] interface Result {}; Result includes Serializer;",
        true,
      ),
      ("[Exposed=*] interface Result {};", false),
      (
        "[Exposed=*] interface Base {}; [Exposed=*] interface Result : Base {};",
        false,
      ),
    ] {
    assert_eq(check_source(definitions + operation), expected)
  }
}

///|
test "FrozenArray is a JSON type when its element type is a JSON type" {
  for
    (source, expected) in [
      ("FrozenArray<long>", true),
      ("FrozenArray<bigint>", false),
    ] {
    guard @parser.Type::parse(@lexer.tokenize(source).exact_view())
      is Some((type_, [])) else {
      fail("expected a complete type")
    }
    assert_eq(is_json_type(type_, Map([])), expected)
  }
}
