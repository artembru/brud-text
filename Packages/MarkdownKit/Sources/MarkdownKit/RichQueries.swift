/// Queries naming what rich mode styles. Capture names are read by
/// `MarkdownElement`; `.marker` captures are hidden off the active line.
enum RichQueries {
    static let block = """
    (atx_heading (atx_h1_marker) @heading.marker) @heading.1
    (atx_heading (atx_h2_marker) @heading.marker) @heading.2
    (atx_heading (atx_h3_marker) @heading.marker) @heading.3
    (atx_heading (atx_h4_marker) @heading.marker) @heading.4
    (atx_heading (atx_h5_marker) @heading.marker) @heading.5
    (atx_heading (atx_h6_marker) @heading.marker) @heading.6
    (setext_heading (paragraph) @heading.1 (setext_h1_underline) @heading.underline)
    (setext_heading (paragraph) @heading.2 (setext_h2_underline) @heading.underline)
    (block_quote) @quote
    (block_quote_marker) @quote.marker
    (fenced_code_block) @codeblock
    (indented_code_block) @codeblock
    (fenced_code_block_delimiter) @codeblock.fence
    (info_string) @codeblock.fence
    (list_marker_minus) @list.bullet
    (list_marker_star) @list.bullet
    (list_marker_plus) @list.bullet
    (list_marker_dot) @list.number
    (list_marker_parenthesis) @list.number
    (list_item) @list.item
    (task_list_marker_unchecked) @task.unchecked
    (task_list_marker_checked) @task.checked
    (list_item (task_list_marker_checked) (paragraph) @task.done)
    (thematic_break) @rule
    (pipe_table) @table
    """

    static let inline = """
    (emphasis) @emphasis
    (strong_emphasis) @strong
    (strikethrough) @strikethrough
    (emphasis_delimiter) @inline.marker
    (code_span) @code
    (code_span_delimiter) @inline.marker
    (inline_link (link_text) @link.text) @link
    (inline_link ["[" "]" "(" ")"] @inline.marker)
    (inline_link (link_destination) @inline.marker)
    (inline_link (link_title) @inline.marker)
    (image (link_destination) @image.source) @image
    (image ["!" "[" "]" "(" ")"] @inline.marker)
    (image (link_destination) @inline.marker)
    (image (link_title) @inline.marker)
    (backslash_escape) @escape
    """
}
