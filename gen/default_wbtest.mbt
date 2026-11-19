///|
test "Boolean and numeric argument defaults follow the rules for their declared types" {
  for
    (type_, value, expected) in [
      ("boolean", "true", true),
      ("boolean", "false", true),
      ("boolean", "1", false),
      ("byte", "127", true),
      ("byte", "128", false),
      ("byte", "-129", false),
      ("octet", "0xff", true),
      ("octet", "0400", false),
      ("long", "1.5", false),
      ("long", "true", false),
      ("bigint", "18446744073709551616", true),
      ("float", "1.5", true),
      ("float", "1e39", false),
      ("float", "340282356779733661637539395458142568448", false),
      ("double", "0", true),
      ("double", "-0x1f", true),
      ("double", "017", true),
      ("double", "18446744073709551616", true),
      ("double", "Infinity", false),
      ("unrestricted float", "Infinity", true),
      ("unrestricted float", "-Infinity", true),
      ("unrestricted double", "NaN", true),
      ("DOMString", "1", false),
      ("any", "true", true),
      ("any", "1.5", true),
    ] {
    let source = "[Exposed=*] interface A { undefined run(optional \{type_} value = \{value}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Integer argument defaults respect the exact finite floating-point boundaries" {
  for
    (type_, maximum) in [
      ("float", "340282346638528859811704183484516925440"),
      (
        "double", "179769313486231570814527423731704356798070567525844996598917476803157260780028538760589558632766878171540458953514382464234321326889464182768467546703537516986049910576551282076245490090389328944075868508455133942304583236903222948165808559332123348274797826204144723168738177180919299881250404026184124858368",
      ),
    ] {
    let beyond_maximum = (@string.parse_bigint(maximum) + 1N).to_string()
    for
      (value, expected) in [
        (maximum, true),
        ("-" + maximum, true),
        (beyond_maximum, false),
        ("-" + beyond_maximum, false),
        (beyond_maximum + ".0", true),
      ] {
      let source = "[Exposed=*] interface A { undefined run(optional \{type_} value = \{value}); };"
      assert_eq(check_source(source), expected, msg=source)
    }
  }
}

///|
test "Argument literal defaults account for typedefs, unions, and nullable types" {
  let definitions = "typedef byte Small; typedef long? MaybeLong; typedef ((Small or boolean) or DOMString) Choice; "
  for
    (type_, value, expected) in [
      ("_Small", "127", true),
      ("Small", "128", false),
      ("Choice", "false", true),
      ("Choice", "127", true),
      ("Choice", "128", false),
      ("Choice", "null", false),
      ("Choice?", "null", true),
      ("(MaybeLong or DOMString)", "null", true),
      ("((long or DOMString)? or boolean)", "null", true),
      ("boolean?", "false", true),
      ("boolean?", "null", true),
      ("long", "null", false),
      ("any", "null", true),
      ("sequence<MaybeLong>", "null", false),
      ("sequence<MaybeLong>?", "null", true),
      ("sequence<Small>", "1", false),
    ] {
    let source = definitions +
      "[Exposed=*] interface A { undefined run(optional \{type_} value = \{value}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "String argument defaults must match a string-capable type" {
  let definitions = "enum Choice { \"中文\", \"\" }; typedef ByteString Bytes; typedef (Bytes or long) ByteOrLong; "
  for
    (type_, value, expected) in [
      ("DOMString", "", true),
      ("DOMString?", "中😀", true),
      ("USVString", "中😀", true),
      ("Choice", "中文", true),
      ("Choice?", "", true),
      ("ByteString", "", true),
      ("ByteString", "éÿ", true),
      ("ByteString", "Ā", false),
      ("ByteString", "中", false),
      ("ByteString?", "😀", false),
      ("_Bytes", "ÿ", true),
      ("Bytes", "Ā", false),
      ("ByteOrLong", "é", true),
      ("ByteOrLong", "中", false),
      ("(Choice or long)", "中文", true),
      ("(DOMString or long)", "😀", true),
      ("(boolean or long)", "1", false),
      ("sequence<DOMString>", "text", false),
      ("long", "1", false),
      ("any", "😀", true),
    ] {
    let source = definitions +
      "[Exposed=*] interface A { undefined run(optional \{type_} value = \"\{value}\"); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Enumeration argument defaults must be declared values" {
  let definitions = "enum Mode { \"auto\", \" manual \", \"\", \"中文\" }; enum OtherMode { \"auto\" }; typedef Mode ModeAlias; typedef Mode? NullableMode; typedef (Mode or long) ModeOrLong; "
  for
    (argument, expected) in [
      ("Mode mode", true),
      ("Mode mode = \"auto\"", true),
      ("Mode mode = \"AUTO\"", false),
      ("Mode mode = \" manual \"", true),
      ("Mode mode = \"manual\"", false),
      ("Mode mode = \"\"", true),
      ("Mode mode = \"中文\"", true),
      ("OtherMode mode = \"\"", false),
      ("Mode mode = undefined", false),
      ("Mode mode = null", false),
      ("Mode mode = []", false),
      ("Mode mode = {}", false),
      ("_ModeAlias mode = \"auto\"", true),
      ("ModeAlias mode = \"unknown\"", false),
      ("ModeAlias mode = undefined", false),
      ("NullableMode mode = null", true),
      ("Mode? mode = \"auto\"", true),
      ("Mode? mode = \"unknown\"", false),
      ("ModeOrLong mode = \"auto\"", true),
      ("ModeOrLong mode = \"unknown\"", false),
      ("ModeOrLong mode = 1", true),
    ] {
    let source = definitions +
      "[Exposed=*] interface A { undefined run(optional \{argument}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Empty sequence defaults require a sequence in the argument type" {
  let definitions = "typedef sequence<long> Values; typedef Values? MaybeValues; typedef (Values or boolean) Choice; typedef (Choice or DOMString) NestedChoice; dictionary Options {}; "
  for
    (type_, expected) in [
      ("sequence<long>", true),
      ("sequence<long>?", true),
      ("_Values", true),
      ("MaybeValues", true),
      ("(sequence<long> or DOMString)", true),
      ("(sequence<long>? or DOMString)", true),
      ("(sequence<long> or DOMString)?", true),
      ("NestedChoice", true),
      ("long", false),
      ("long?", false),
      ("any", false),
      ("Options", false),
      ("(Options or long)", false),
      ("(long or DOMString)?", false),
      ("record<DOMString, sequence<long>>", false),
      ("async_sequence<long>", false),
    ] {
    let source = definitions +
      "[Exposed=*] interface A { undefined run(optional \{type_} values = []); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}

///|
test "Empty dictionary defaults require a dictionary in the argument type" {
  let definitions = "dictionary _Options {}; typedef Options Settings; typedef (Settings or boolean) Choice; typedef (Choice or DOMString) NestedChoice; "
  for
    (type_, expected) in [
      ("Options", true),
      ("_Settings", true),
      ("(Options or long)", true),
      ("NestedChoice", true),
      ("Options?", false),
      ("(Options or long)?", false),
      ("long", false),
      ("long?", false),
      ("object", false),
      ("any", false),
      ("(long or DOMString)", false),
      ("record<DOMString, Options>", false),
      ("sequence<Options>", false),
      ("(sequence<Options> or DOMString)", false),
    ] {
    let source = definitions +
      "[Exposed=*] interface A { undefined run(optional \{type_} options = {}); };"
    assert_eq(check_source(source), expected, msg=source)
  }
}
