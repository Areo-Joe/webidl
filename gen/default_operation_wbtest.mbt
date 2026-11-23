///|
test "Default requires a regular operation with default method steps" {
  for
    (source, expected) in [
      ("[Exposed=*] interface A { [Default] object toJSON(); };", true),
      (
        "typedef object Result; [Exposed=*] interface A {}; partial interface A { [Default] Result toJSON(); };",
        true,
      ),
      ("interface mixin M { [Default] object toJSON(); };", true),
      (
        "interface mixin M {}; partial interface mixin M { [Default] object run(); };",
        false,
      ),
      ("[Exposed=*] namespace N { [Default] object run(); };", false),
      (
        "[Exposed=*] namespace N {}; partial namespace N { [Default] DOMString toJSON(); };",
        false,
      ),
      ("callback interface C { [Default] object run(); };", false),
      ("[Exposed=*] interface A { [Default] undefined run(); };", false),
      ("[Exposed=*] interface A { [Default] DOMString toJSON(); };", false),
      ("[Exposed=*] interface A { [Default] object? toJSON(); };", false),
      (
        "typedef object? Result; [Exposed=*] interface A { [Default] Result toJSON(); };",
        false,
      ),
      ("[Exposed=*] interface A { [Default] static object run(); };", false),
      ("[Exposed=*] interface A { [Default=Name] undefined run(); };", true),
      ("[Exposed=*] interface A { DOMString toJSON(); };", true),
    ] {
    assert_eq(check_source(source), expected)
  }
}
