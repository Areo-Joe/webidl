///|
test "A trailing dictionary argument without required members needs an explicit optional default" {
  for
    (arguments, expected) in [
      ("Options options", false),
      ("optional Options options", false),
      ("optional Options options = {}", true),
      ("Options options, long count", true),
      ("Options options, optional long count = 0", false),
      ("Options options, long... values", false),
      ("optional Options options = {}, long... values", true),
      ("Options... options", false),
      ("Options first, long count, optional Options last = {}", true),
      ("Options first, long count, optional Options last", false),
      ("sequence<Options> options", true),
    ] {
    let source = "dictionary Options {}; [Exposed=*] interface A { undefined run(\{arguments}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Dictionary argument defaults account for required members in partials and ancestors" {
  for
    (definitions, expected) in [
      ("dictionary Options { required long count; };", true),
      (
        "dictionary Options {}; partial dictionary Options { required long count; };",
        true,
      ),
      (
        "dictionary Options : Base {}; dictionary Base { required long count; };",
        true,
      ),
      (
        "dictionary Options : Middle {}; dictionary Middle : _Base {}; dictionary Base {}; partial dictionary Base { required long count; };",
        true,
      ),
      (
        "dictionary Options : Base {}; dictionary Base {}; partial dictionary Base { long count; };",
        false,
      ),
    ] {
    let source = definitions +
      " [Exposed=*] interface A { undefined run(Options options); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Dictionary argument defaults account for typedefs and flattened union members" {
  let definitions = "dictionary _Options {}; typedef Options Config; typedef ((Config or long) or DOMString) Choice; "
  for
    (argument, expected) in [
      ("Config value", false),
      ("optional Config value = {}", true),
      ("(Options or long) value", false),
      ("Choice value", false),
      ("optional Choice value", false),
      ("optional Choice value = 0", true),
      ("(sequence<Config> or long) value", true),
    ] {
    let source = definitions +
      "[Exposed=*] interface A { undefined run(\{argument}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Dictionary argument defaults are validated in shared argument lists" {
  for
    (prefix, suffix) in [
      ("[Exposed=*] interface A { constructor(", "); };"),
      ("callback C = undefined (", ");"),
      ("[Exposed=*, LegacyFactoryFunction=Create(", ")] interface A {};"),
      ("[Exposed=*] interface A { async_iterable<long>(", "); };"),
    ] {
    let declaration = "dictionary Options {}; " + prefix
    assert_false(check_source(declaration + "Options options" + suffix))
    assert_true(
      check_source(declaration + "optional Options options = {}" + suffix),
    )
  }
}
