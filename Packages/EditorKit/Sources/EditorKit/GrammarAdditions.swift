/// Highlight rules added after a grammar's own, so that every language tells
/// the same things apart. A capture named `syntax.role.<SyntaxRole>` wins
/// over the grammar's capture of the same characters: it comes later and its
/// name has more parts, which is how matches are ordered.
enum GrammarAdditions {
    static let rolePrefix = "syntax.role."

    static func highlights(for language: EditorLanguage) -> String {
        byLanguage[language] ?? ""
    }

    private static let byLanguage: [EditorLanguage: String] = [
        .json: json, .html: html, .toml: toml, .css: css, .yaml: yaml,
        .javascript: scriptShared + javascript + jsx,
        .typescript: scriptShared + typescript,
        .tsx: scriptShared + typescript + jsx,
        .python: python, .shell: shell, .swift: swift,
    ]

    private static let json = """
    (pair key: (string) @syntax.role.key)
    ["{" "}" "[" "]" "," ":"] @syntax.role.punctuation
    """

    private static let html = """
    (quoted_attribute_value) @syntax.role.string
    (entity) @syntax.role.escape
    (doctype) @syntax.role.keyword
    "=" @syntax.role.punctuation
    """

    private static let toml = """
    [(bare_key) (quoted_key)] @syntax.role.key
    (table [(bare_key) (quoted_key)] @syntax.role.definition)
    (table (dotted_key (_) @syntax.role.definition))
    (table_array_element [(bare_key) (quoted_key)] @syntax.role.definition)
    (table_array_element (dotted_key (_) @syntax.role.definition))
    [(offset_date_time) (local_date_time) (local_date) (local_time)] @syntax.role.number
    (escape_sequence) @syntax.role.escape
    """

    private static let css = """
    [(property_name) (feature_name)] @syntax.role.key
    [(class_name) (id_name)] @syntax.role.definition
    (pseudo_class_selector (class_name) @syntax.role.attribute)
    [(color_value) (unit)] @syntax.role.number
    (color_value "#" @syntax.role.number)
    ["{" "}" "(" ")" "[" "]" ";" "." "::"] @syntax.role.punctuation
    """

    private static let yaml = """
    (block_mapping_pair key: (flow_node [(double_quote_scalar) (single_quote_scalar)] @syntax.role.key))
    (block_mapping_pair key: (flow_node (plain_scalar (_) @syntax.role.key)))
    (flow_pair key: (flow_node [(double_quote_scalar) (single_quote_scalar)] @syntax.role.key))
    (flow_pair key: (flow_node (plain_scalar (_) @syntax.role.key)))
    (escape_sequence) @syntax.role.escape
    """

    /// JavaScript, TypeScript and TSX.
    private static let scriptShared = """
    (function_declaration name: (identifier) @syntax.role.definition)
    (function_expression name: (identifier) @syntax.role.definition)
    (method_definition name: (property_identifier) @syntax.role.definition)
    (method_definition name: (property_identifier) @syntax.role.keyword
     (#eq? @syntax.role.keyword "constructor"))
    (variable_declarator name: (identifier) @syntax.role.definition
     value: [(function_expression) (arrow_function)])
    (arrow_function parameter: (identifier) @syntax.role.parameter)
    (escape_sequence) @syntax.role.escape
    (template_substitution ["${" "}"] @syntax.role.punctuation)
    ":" @syntax.role.punctuation

    """

    private static let javascript = """
    (class_declaration name: (identifier) @syntax.role.definition)
    (formal_parameters (identifier) @syntax.role.parameter)
    (formal_parameters (assignment_pattern left: (identifier) @syntax.role.parameter))
    (formal_parameters (rest_pattern (identifier) @syntax.role.parameter))

    """

    private static let typescript = """
    ((identifier) @syntax.role.number (#match? @syntax.role.number "^[A-Z_][A-Z\\\\d_]+$"))
    (class_declaration name: (type_identifier) @syntax.role.definition)
    (abstract_class_declaration name: (type_identifier) @syntax.role.definition)
    (interface_declaration name: (type_identifier) @syntax.role.definition)
    (type_alias_declaration name: (type_identifier) @syntax.role.definition)
    (enum_declaration name: (identifier) @syntax.role.definition)
    (required_parameter pattern: (identifier) @syntax.role.parameter)
    (required_parameter pattern: (rest_pattern (identifier) @syntax.role.parameter))
    (optional_parameter pattern: (identifier) @syntax.role.parameter)

    """

    private static let jsx = """
    (jsx_opening_element name: (_) @syntax.role.tag)
    (jsx_closing_element name: (_) @syntax.role.tag)
    (jsx_self_closing_element name: (_) @syntax.role.tag)
    (jsx_attribute (property_identifier) @syntax.role.attribute)
    (jsx_opening_element ["<" ">"] @syntax.role.punctuation)
    (jsx_closing_element ["</" ">"] @syntax.role.punctuation)
    (jsx_self_closing_element ["<" "/>"] @syntax.role.punctuation)
    """

    private static let python = """
    (function_definition name: (identifier) @syntax.role.definition)
    (class_definition name: (identifier) @syntax.role.definition)
    (parameters (identifier) @syntax.role.parameter)
    (lambda_parameters (identifier) @syntax.role.parameter)
    (typed_parameter (identifier) @syntax.role.parameter)
    (default_parameter name: (identifier) @syntax.role.parameter)
    (typed_default_parameter name: (identifier) @syntax.role.parameter)
    (list_splat_pattern (identifier) @syntax.role.parameter)
    (dictionary_splat_pattern (identifier) @syntax.role.parameter)
    (keyword_argument name: (identifier) @syntax.role.parameter)
    ["(" ")" "[" "]" "{" "}" "," ":" "." ";"] @syntax.role.punctuation
    """

    private static let shell = """
    (function_definition name: (word) @syntax.role.definition)
    ["local" "declare" "typeset" "readonly" "export" "unset"] @syntax.role.call
    ((word) @syntax.role.number (#match? @syntax.role.number "^[0-9]+$"))
    (number) @syntax.role.number
    (test_operator) @syntax.role.attribute
    ((command argument: (word) @syntax.role.attribute) (#match? @syntax.role.attribute "^-"))
    ["=" "+=" "==" "!=" "=~" "||" "+" "-" "*" "/" "%" "++" "--" "-=" "!" "<=" ">=" "&"] @syntax.role.operator
    (simple_expansion "$" @syntax.role.variable)
    (special_variable_name) @syntax.role.variable
    ["(" ")" "((" "))" "{" "}" "[" "]" "[[" "]]" ";" ";;" "$(" "$((" "${"] @syntax.role.punctuation
    """

    private static let swift = """
    (function_declaration name: (simple_identifier) @syntax.role.definition)
    (protocol_function_declaration name: (simple_identifier) @syntax.role.definition)
    (class_declaration name: (type_identifier) @syntax.role.definition)
    (protocol_declaration name: (type_identifier) @syntax.role.definition)
    (typealias_declaration name: (type_identifier) @syntax.role.definition)
    ["actor" "is" "associatedtype"] @syntax.role.keyword
    """
}
