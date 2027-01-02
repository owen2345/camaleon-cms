# frozen_string_literal: true

# After "<!--" and then "<script" in the text of a script element, a browser reads the next "</script>" as
# a part of that text. A "-->" after that "<!--" ends this rule. TinyMCE ended the element at the first
# "</script>". So the text editor of a trusted role stored the script cut at that place, and the rest of
# the text became content. Each text editor now ends a script element where a browser ends it.
#
# The editor runs in the browser, so a request spec cannot show this.
RSpec.describe 'The end of a script element in a text editor', :js do
  include_context 'with the content editor of a post'

  # An old technique hides a script in a comment and writes a second script from it.
  let(:script) { '<script><!--<script></script><noscript><b></noscript>--></script>' }

  # Pastes the markup after "written" with a paste event. Returns the items that the dialog box lists. The
  # choice is the button to click in that dialog box: "remove" or "keep". A script clicks it, because a click
  # of the mouse can miss the button while the dialog box opens.
  def paste(markup, choice: nil, editor: 'post_content')
    page.execute_script(<<~JS, markup, editor)
      var editor = tinymce.get(arguments[1]);
      editor.setContent('<p>written</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      var clipboard = new DataTransfer();
      clipboard.setData('text/html', arguments[0]);
      editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
    JS
    items = page.evaluate_script(<<~JS)
      [].map.call(document.querySelectorAll('.mce-window .cama-paste-item'), function (item) { return item.textContent; })
    JS
    page.execute_script("document.querySelector('.mce-window .mce-cama-paste-#{choice} button').click()") if choice
    wait_until { !page.evaluate_script("!!document.querySelector('.mce-window')") }
    page.evaluate_async_script('setTimeout(arguments[0], 20)')
    items
  end

  def content(editor = 'post_content')
    page.evaluate_script('tinymce.get(arguments[0]).getContent()', editor)
  end

  # Inserts the markup at the end of a paragraph with the text "w", as a script of a page does.
  def insert_markup(markup)
    page.execute_script(<<~JS, markup)
      var editor = tinymce.get('post_content');
      editor.setContent('<p>w</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      editor.insertContent(arguments[0]);
    JS
  end

  # Puts the markup in after the first character of that element, and then the text "|" at the caret. The
  # markup goes in as an insert, as a paste, or as a script sets it at the selection.
  def put_at_caret(content, selector, markup, how = 'insert')
    page.evaluate_script(<<~JS, content, selector, markup, how)
      (function (content, selector, markup, how) {
        var editor = tinymce.get('post_content');
        editor.setContent(content);
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector(selector).firstChild, 1);
        try {
          if (how === 'set') editor.selection.setContent(markup);
          else if (how === 'paste') editor.execCommand('mceInsertContent', false, { content: markup, paste: true });
          else editor.insertContent(markup);
          editor.insertContent('|');
        } catch (error) { return 'error: ' + error.message; }
        return editor.getContent();
      })(arguments[0], arguments[1], arguments[2], arguments[3])
    JS
  end

  it 'keeps the whole script element for a trusted role, also at a second save' do
    open_editor_as

    first = through_the_editor("<p>a</p>#{script}<p>c</p>")

    expect(first).to eq("<p>a</p>\n#{script}\n<p>c</p>")
    expect(through_the_editor(first)).to eq(first)
  end

  it 'removes the whole script element for a role that is not trusted, also at a second save' do
    open_editor_as_writer

    first = through_the_editor("<p>a</p>#{script}<p>c</p>")

    expect(first).to eq("<p>a</p>\n<p>c</p>")
    expect(through_the_editor(first)).to eq(first)
  end

  it 'ends the script element at the first end tag when no "<script" in a comment with no "-->" comes before it' do
    open_editor_as

    ['<script>a("<p></p>")</script>', '<script><!-- a() --></script>', '<script>a("<script>")</script>',
     '<script><!--<scripts></script>', '<script><!--<script>--></script>'].each do |markup|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{markup}\n<p>c</p>")
    end
  end

  # The two "-" of "<!--" can also start the "-->" that ends the comment.
  it 'reads "<!-->" in the text of a script element as a whole comment' do
    open_editor_as

    ['<script><!--><script></script>', '<script><!---><script></script>',
     '<script><!--<script><!--></script>'].each do |markup|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{markup}\n<p>c</p>")
    end
  end

  it 'ends no script element at a tag whose name only starts with "script"' do
    open_editor_as
    markup = '<script>a("</scripts>")</script>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{markup}\n<p>c</p>")
  end

  # In an svg element, a browser reads a CDATA section of a script element as plain text.
  it 'keeps the content after a script element of an svg element with a CDATA section' do
    open_editor_as_writer
    text = '<![CDATA[a("<!--<script>")]]>'

    ['<svg>%s</svg>', '<svg><svg></svg>%s</svg>', '<math>%s</math>', '<svg id="</svg>">%s</svg>',
     '<svg></math>%s</svg>',
     '<svg><script><![CDATA[b("<svg><script></script></svg>")]]></script>%s</svg>'].each do |markup|
      element = format(markup, "<script>#{text}</script>")
      expect(through_the_editor("<p>a</p>#{element}<p>c</p>")).to eq("<p>a</p>\n<p>c</p>")
    end
  end

  # A foreignObject element holds HTML. There, the text "<![CDATA[" has no special function in a script element.
  it 'reads a CDATA section of a script element of HTML as a browser reads it' do
    open_editor_as_writer
    text = '<![CDATA[a("<!--<script>")]]>'

    ['<svg></svg>%s', '<svg/>%s', '<svg><foreignObject>%s</foreignObject></svg>',
     '<svg><desc>%s</desc></svg>',
     '<script>b("<svg>")</script>%s', '<script><!--<script></script><svg>--></script>%s',
     '<style>/* <svg> */</style>%s'].each do |markup|
      element = format(markup, "<script>#{text}</script>")
      expect(through_the_editor("<p>a</p>#{element}<p>c</p>")).to eq('<p>a</p>')
    end
  end

  # A browser reads the text of a script element of svg or MathML as markup. There, a comment holds no end tag,
  # and "--!>" ends a comment too.
  it 'ends a script element of an svg element after a comment that holds an end tag' do
    open_editor_as_writer

    ['<svg><script><!-- </script><p>x</p> --></script></svg>',
     '<math><script><!-- </script><p>x</p> --!></script></math>',
     '<svg><script><!--<script></script><p>x</p>--></script></svg>'].each do |markup|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>c</p>")
    end
  end

  it 'keeps a script of an svg element with an end tag in a comment for a trusted role, also at a second save' do
    open_editor_as
    script = '<svg><script><!-- </script><p>x</p> --></script></svg>'

    first = through_the_editor("<p>a</p>#{script}<p>c</p>")

    expect(first).to eq("<p>a</p>\n<p>#{script}</p>\n<p>c</p>")
    expect(through_the_editor(first)).to eq(first)
  end

  # A browser reads "<![CDATA[" only in upper case as the start of a CDATA section.
  it 'reads no CDATA section at a start in lower case' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><svg><script><![cdata[x</script></svg><p>c</p>')).to eq("<p>a</p>\n<p>c</p>")
  end

  # A start tag such as "<p>" ends an svg element, and the script element in it. An end tag of an element
  # around the script element ends the script element too.
  it 'ends a script element of an svg element at a tag that ends an element around it' do
    open_editor_as_writer

    { '<svg><script>x<p>b</p></script></svg>' => "<p>b</p>\n", '<svg><g><script>x</g></svg>' => '',
      '<svg><script>x</svg>' => '', '<svg><script href="x"/><circle r="1"/></svg>' => '' }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # An end tag of an HTML element around an svg element ends the svg element too. The script element after
  # it is an element of HTML, where "<![CDATA[" has no special function.
  it 'reads a script element as HTML after an end tag that ends an svg element' do
    open_editor_as_writer

    ['<div><svg></div>', '<div><svg><g></div>'].each do |markup|
      expect(through_the_editor("<p>a</p>#{markup}<script>b(\"<![CDATA[\")</script><p>c</p>"))
        .to eq("<p>a</p>\n<div></div>\n<p>c</p>")
    end
  end

  # Each step of the editor reads the markup after such an end tag as HTML. A "/" before the end of a start
  # tag ends only an element of svg or MathML. So the text after that tag stays in its element.
  it 'reads a start tag with a "/" as HTML after an end tag that ends an svg element' do
    open_editor_as_writer
    table = "<table>\n<tbody>\n<tr>\n<td>&nbsp;</td>\n</tr>\n</tbody>\n</table>\n"

    { '<div><svg></div><section/>t</section>' => "<div></div>\n<section>t</section>\n",
      '<h1><svg></h2><section/>t</section>' => "<section>t</section>\n",
      '<table><tbody><tr><td><svg></td></tr></tbody></table><section/>t</section>' => "#{table}<section>t</section>\n",
      '<div><svg></div><script/>t</script>' => "<div></div>\n", '<div><svg></div><title/>t</title>' => "<div></div>\n",
      '<div><svg></div><style/><script></scripts></style>' => "<div></div>\n",
      '<form><svg></form><title/>t</title></svg>' => "<form></form>\n<p>t</p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # A browser ignores one line feed after the start tag of a textarea element of HTML. The editor keeps that
  # line feed for a textarea element after such an end tag too.
  it 'keeps the first line feed of a textarea element after such an end tag for a trusted role' do
    open_editor_as

    expect(through_the_editor("<h1><svg></h2><textarea>\nq</textarea>"))
      .to eq("<h1><svg></svg></h1>\n<p><textarea>\nq</textarea></p>")
  end

  it 'keeps the text of an HTML element after such an end tag for a trusted role' do
    open_editor_as

    { '<div><svg></div><section/>t</section>' => "<div><svg></svg></div>\n<section>t</section>\n",
      '<div><svg></div><script/>t</script>' => "<div><svg></svg></div>\n<script>t</script>\n",
      '<div><svg></div><title/>t</title>' => "<div><svg></svg></div>\n<title>t</title>\n",
      '<div><svg></div><style/><script></scripts></style>' =>
        "<div><svg></svg></div>\n<style><script></scripts></style>\n",
      '<div><svg></div><noscript><b>x</noscript>' => "<div><svg></svg></div>\n<noscript><b>x</noscript>\n",
      '<form><svg></form><title/>t</title></svg>' =>
        "<form><svg><title></title>t</svg></form>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # The list of the open elements around an svg element follows these rules of a browser. A start tag can end
  # a p element, a list item, a heading, a button element or a select element. A body start tag opens no
  # element, and a table cell gets its tbody and tr elements. The end tag of a form element ends no other
  # element, and the end tag of a formatting element keeps a block open.
  it 'follows the rules of a browser for the elements around an svg element' do
    open_editor_as_writer
    section = "<section>t</section>\n"

    { '<span><p>a<div>b</div><svg></span>' => "<p>a</p>\n<div>b</div>\n#{section}",
      '<span><dd>a<dt>b</dt><svg></span>' => "<p><span>ab</span></p>\n#{section}",
      '<span><li><b>a<li>b</li><svg></span>' =>
        "<p><span></span></p>\n<ul>\n<li><strong>a</strong></li>\n<li>b</li>\n</ul>\n<br />\n#{section}",
      '<span><h1>a<h2>b</h2><svg></span>' => "<h1>a</h1>\n<h2>b</h2>\n#{section}",
      '<span><button>x<button>y</button><svg></span>' =>
        "<p><span><button>x</button><button>y</button></span></p>\n#{section}",
      '<span><select><select>x<svg></span>' => "<p><span><select>x</select></span></p>\n#{section}",
      '<span><body>a<svg></span>' => "<p><span>a</span></p>\n#{section}",
      '<table><td>a<svg></tbody>' => "<p>a</p>\n#{section}",
      '<table><tbody><td>a<svg></tr>' => "<p>a</p>\n#{section}",
      '<form><div><svg></form></div>' => "<form>\n<div></div>\n</form>\n#{section}",
      '<a><div><svg></a><svg></div>' => "<div></div>\n#{section}" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<section/>t</section><p>c</p>"))
        .to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # In an svg element, a browser gives the end tag "</foreignObject>" its SVG name, which ends no element of
  # HTML. A browser ignores the start tag of a table cell in a template element that starts with a div
  # element. So the svg element stays open, and the section element is an empty element of svg.
  it 'keeps an svg element open at a tag that a browser does not apply to the elements around it' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><foreignobject><svg></foreignObject><section/>t</section><p>c</p>'))
      .to eq("<p>a</p>\n<section></section>\n<p>t</p>\n<p>c</p>")
    expect(through_the_editor('<p>a</p><template><div><td><svg></td><section/>t</section><p>c</p>'))
      .to eq("<p>a</p>\n<div><br />\n<section></section>\nt\n<p>c</p>\n</div>")
  end

  # An input start tag ends an open select element. So the end tag of the select element ends nothing, and
  # the svg or math element stays open. The section element and the script element are then in that element.
  it 'ends a select element at an input start tag before an svg element' do
    open_editor_as_writer
    input = "<p><input type=\"text\" /></p>\n"
    section = "<section></section>\n<p>t</p>\n"

    { '<select><input><svg></select><section/>t</section>' => "#{input}#{section}",
      '<svg><foreignObject><select><input><svg></select><section/>t</section>' => "#{input}#{section}",
      '<select><input><math></select><script><!-- </script> -->X</script>' => input }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # In a colgroup element, a start tag that is no col start tag ends that element. So after an svg start tag,
  # the end tag of the colgroup element ends nothing, and the script element is an element of svg. In a
  # table, a col start tag ends an svg element. The script element after it is then an element of HTML.
  it 'ends a colgroup element at a start tag that is no col start tag' do
    open_editor_as_writer
    script = '<script><!-- </script> -->X</script>'

    { "<table><colgroup><svg></colgroup>#{script}" => "<p>a</p>\n<p>c</p>",
      "<template><colgroup><svg></colgroup>#{script}" => "<p>a</p>\n<p>c</p>",
      "<table><svg><desc><col></desc>#{script}" => "<p>a</p>\n<p>--&gt;Xc</p>" }.each do |markup, stored|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq(stored)
    end
  end

  # A browser sets how a template element reads a table part at the first start tag in that element. A meta
  # start tag sets nothing. After an img or an svg start tag, the element ignores the start tag of a table
  # part. After a col start tag, it ignores each start tag that is no col or template start tag.
  it 'reads a table part in a template element as the first start tag in that element sets it' do
    open_editor_as_writer
    html = "<section>t</section>\n"
    svg = "<section></section>\n<p>t</p>\n"

    { '<template><meta><tr><svg></tr>' => html,
      '<template><img><tr><svg></tr>' => "<p><img /></p>\n#{svg}",
      '<template><col><svg><template>' => html,
      '<template><svg><desc><td></desc>' => "<br />\n#{svg}",
      '<template><tr></tr><svg><foreignObject><caption></foreignObject>' => "<br />\n#{svg}" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<section/>t</section><p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # In a template element with no table, a table end tag ends an open row or caption, and the svg element in
  # it. In a cell, a browser ignores that tag.
  it 'ends a row or a caption of a template element at a table end tag' do
    open_editor_as_writer
    html = "<section>t</section>\n"

    { '<div><template><tr><svg></table></div>' => "<div></div>\n#{html}",
      '<template><caption><svg></table>' => html,
      '<template><td><svg></table>' => "<section></section>\n<p>t</p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<section/>t</section><p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # In a table, a table start tag outside a cell and a caption ends that table. So the second table end tag
  # ends nothing, and the svg element stays open. In a cell, the tag opens a table in that cell. A template
  # element that holds a row group ignores the tag.
  it 'ends a table element at a table start tag outside a cell' do
    open_editor_as_writer
    svg = "<section></section>\n<p>t</p>\n"
    cell = "<table>\n<tbody>\n<tr>\n<td>&nbsp;</td>\n</tr>\n</tbody>\n</table>\n"

    { '<table><table></table><svg></table>' => svg,
      '<table><tr><td><table></table><svg></table>' => "#{cell}<section>t</section>\n",
      '<template><tbody></tbody><table><svg></table>' => svg }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<section/>t</section><p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # In a math element, Chrome gives the end tag "</foreignObject>" no SVG name. So that tag ends no
  # foreignObject element there, and the mi element reads the section start tag as HTML. In an svg element,
  # the tag ends the foreignObject element.
  it 'ends no foreignObject element at its end tag in a math element' do
    open_editor_as_writer

    { '<svg><foreignObject><math><mi></foreignObject>' => "<section>t</section>\n",
      '<svg><foreignObject><svg><g></foreignObject>' => "<section></section>\n<p>t</p>\n",
      '<math><foreignObject><mi><svg></foreignObject></svg>' => "<section>t</section>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<section/>t</section><p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # A browser reads the character references in the value of the encoding attribute. So each of these
  # annotation-xml elements holds HTML, and the script element in it ends at the first script end tag.
  it 'reads the character references in the encoding of an annotation-xml element' do
    open_editor_as_writer

    ['text&#47;html', 'text&#47html', 'TEXT&sol;HTML'].each do |encoding|
      script = '<script><!-- </script> -->words'
      markup = "<math><annotation-xml encoding=\"#{encoding}\">#{script}</annotation-xml></math>"
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>--&gt;words</p>\n<p>c</p>")
    end
  end

  # An hr start tag ends an open p element. In a ruby element, an rt start tag ends an open p element too.
  # After a form start tag, a browser ignores a second form start tag. So in each row, the end tag of the
  # foreignObject element ends that element, and the script element after it is an element of svg. With
  # no ruby element, the rt start tag ends no p element, and the script element is an element of HTML.
  it 'ends the elements of HTML in an svg element at an hr or rt start tag, and opens no second form element' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { '<p>t<hr>' => "<p>t</p>\n<hr />\n",
      '<ruby><p>x<rt>y</rt></ruby>' => "<p>xy</p>\n",
      '<form>a<form>b</form>' => "<form>a</form><form>b</form>\n",
      '<p>x<rt>y</rt>' => "<p>xy</p>\n<p>]]&gt;</p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p><svg><foreignObject>#{markup}</foreignObject>#{script}</svg><p>c</p>"))
        .to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # An hr start tag also ends a p element around an svg element. So the end tag of the span element ends the
  # svg element, and the section element is an element of HTML.
  it 'ends a p element around an svg element at an hr start tag' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><span><p>a<hr><svg></span><section/>t</section><p>c</p>'))
      .to eq("<p>a</p>\n<p>a</p>\n<hr />\n<section>t</section>\n<p>c</p>")
  end

  # An xmp start tag ends an open p element. So the span end tag ends the svg element, and the script
  # element is an element of HTML. In a foreignObject element, the end tag of that element then ends it,
  # and the script element is an element of svg.
  it 'ends a p element at an xmp start tag' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { "<span><p>b<xmp></xmp><svg></span>#{script}" => "<p>b</p>\n<p>]]&gt;</p>\n",
      "<svg><foreignObject><p>b<xmp></xmp></foreignObject>#{script}</svg>" => "<p>b</p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # A form end tag first ends a p element or a list item on top of the form element. It then takes only the
  # form element off the list. So the span end tag ends the svg element, and the script element is an
  # element of HTML. In a foreignObject element, the end tag of that element ends it, and the script element
  # is an element of svg.
  it 'ends an element with an optional end tag at a form end tag' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { "<span><form><p></form><svg></span>#{script}" => "<form>\n<br />\n</form>\n<p>]]&gt;</p>\n",
      "<span><form><li></form><svg></span>#{script}" => "<form>\n<ul>\n<li></li>\n</ul>\n</form>\n<p>]]&gt;</p>\n",
      "<svg><foreignObject><form><p>t</form></foreignObject>#{script}</svg>" => "<form>\n<p>t</p>\n</form>\n" }
      .each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # A form end tag in a table ends no form element around that table. A browser then ignores each form end
  # tag up to the next form start tag. So the form element stays open, the span end tag ends nothing, and the
  # script element is an element of svg.
  it 'ignores a form end tag after a form end tag that ended no element' do
    open_editor_as_writer
    markup = '<span><form><table></form></table></form><svg></span><script><!-- </script> x() --></script></svg>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<form></form>\n<p>c</p>")
  end

  # After the first form end tag here, the form element stays open, and the next form start tag opens a
  # second form element in it. Chrome reads the end tag of the second one also as each other end tag. So
  # that tag ends the first form element too, with the svg element in it. The script element is then an
  # element of HTML.
  it 'ends a form element around a second form element at the end tag of the second one' do
    open_editor_as_writer
    markup = '<span><form><table></form></table><form><svg></form></span><script><!-- </script> x() --></script></svg>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>"))
      .to eq("<p>a</p>\n<form></form>\n<p>x() --&gt;</p>\n<p>c</p>")
  end

  # With an svg element open in the form element, a form end tag ends no p element. The svg element is on
  # top of that element. So the span end tag ends nothing, the svg element stays open, and the "/" ends the
  # section element.
  it 'ends no p element at a form end tag while an svg element is open in the form element' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><span><form><p><svg></form></span><section/>t</section><p>c</p>'))
      .to eq("<p>a</p>\n<form>\n<br />\n</form>\n<section></section>\n<p>t</p>\n<p>c</p>")
  end

  # A form end tag ends a list item on top of the form element. So the end tag of the foreignObject element
  # ends that element, and the circle and rect elements stay two elements of svg.
  it 'keeps two elements of svg apart after a foreignObject element with a form end tag' do
    open_editor_as
    markup = '<svg><foreignObject><form><li>t</form></foreignObject><circle r="5"/><rect/></svg>'
    stored = '<svg><foreignobject><form><li>t</li></form></foreignobject><circle r="5"></circle><rect></rect></svg>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>#{stored}</p>\n<p>c</p>")
  end

  # In a table, outside a cell, a browser ends a form element at its start tag. A table around a
  # foreignObject element also ends a form element in that element. So the span end tag ends the svg
  # element, and the script element is an element of HTML. In a cell, the form element stays open, and the
  # script element is an element of svg.
  it 'ends a form element at its start tag in a table' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { '<table><span><form><svg></span>%s</table>' => "<p>]]&gt;</p>\n",
      '<template><tr><span><form><svg></span>%s</template>' => "<div><form></form></div>\n<p>]]&gt;</p>\n",
      '<table><svg><foreignObject><span><form><svg></span>%s</foreignObject></svg></table>' => "<p>]]&gt;</p>\n",
      '<table><td><span><form><svg></span>%s</table>' => "<br />\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{format(markup, script)}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # With a template element open, a browser reads a form end tag as each other end tag. A special element
  # such as div stops that tag. So the form element stays open, and the div end tag ends the svg element. The
  # script element is then an element of HTML. A span element does not stop the tag, which ends the form
  # element. The script element is then an element of svg.
  it 'reads a form end tag in a template element as each other end tag' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { '<template><form><div></form><svg></div>%s</template>' => "<form>\n<div></div>\n</form>\n<p>]]&gt;</p>\n",
      '<template><form><span></form><svg></span>%s</template>' => "<form><span></span></form>\n",
      '<template><svg><foreignObject><form><span></form></foreignObject>%s</svg></template>' =>
        "<form><span></span></form>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{format(markup, script)}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # After a col start tag, a template element ignores each other start tag, also a script start tag. A
  # browser then reads the text after that tag as markup. So the template end tag ends the template element,
  # and the script element after it is an element of svg.
  it 'reads the text after a script start tag as markup in a template element that ignores the tag' do
    open_editor_as_writer
    markup = '<template><col><script></template><svg><script><!-- </script> -->X</script></svg>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>c</p>")
  end

  # A template element after a col start tag ignores a script start tag, also in content with no svg or math
  # element. So the paragraph after the template end tag is no text of a script element.
  it 'reads the text after an ignored script start tag as markup in content with no svg element' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><template><col><script></template><p>x</p><p>c</p>'))
      .to eq("<p>a</p>\n<p>x</p>\n<p>c</p>")
  end

  # A template element after a col start tag also ignores the text and the other tags in it, but it reads a
  # template element. For TinyMCE, the text of the ignored script element goes up to the end tag of the
  # template element that ignored it. So no part of that text is content. A comment start, a col tag or a
  # template element in that text does not change this.
  it 'keeps no text of a script element whose start tag a template element ignores' do
    open_editor_as_writer

    ['<template><col><script>a()</script></template><svg></svg>',
     '<svg></svg><template><col><script>if (a<b) x()</script><col><script>y()</script></template>',
     '<svg></svg><template><col><script>var x = "<?xml v?>"; var key = "k";</script></template>',
     '<svg></svg><template><col><script>s = "<col>" + key;</script></template>',
     '<svg></svg><template><col><script>s = "<template></template>" + key;</script></template>'].each do |markup|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>c</p>")
    end
  end

  # TinyMCE reads no script start tag with a quote after its name. So it reads the second script start tag
  # here, which the template element ignores too. The text of that script element ends at the template end
  # tag, and the paragraph after it stays.
  it 'ends each script element that a template element ignores at the template end tag' do
    open_editor_as_writer
    markup = '<svg></svg><template><col><script "x"></script><script>b()</script></template>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>&lt;script \"x\"&gt;</p>\n<p>c</p>")
  end

  # A browser drops a tag whose value has a first quote and no second one, with the markup after it. TinyMCE
  # ends that tag at its first ">", and reads the script element after it. That element still ends where the
  # rules of a browser end it, so no part of its text is content.
  it 'keeps no text of a script element after a tag whose value has no second quote' do
    open_editor_as_writer

    ['<script><!--<script></script>S--></script>', '<svg><script><!-- </script> -->S</script></svg>'].each do |script|
      expect(through_the_editor("<p title=\"x>b</p>#{script}<p>d</p>")).to eq("<p title=\"&quot;x\">b</p>\n<p>d</p>")
    end
  end

  # After eight rounds, the steps of a browser for an a start tag leave a copy of the first a element open.
  # The a end tag then ends that copy with the svg element in it. With seven div elements, the steps end the
  # first a element, and the svg element stays open.
  it 'keeps the copy of an a element that the steps of a browser leave open' do
    open_editor_as_writer

    { 8 => "<section>t</section>\n", 7 => "<section></section>\n<p>t</p>\n" }.each do |count, kept|
      written = "<a>#{'<div>' * count}<a></a><svg></a><section/>t</section>"
      divs = "#{"<div>\n" * (count - 1)}<div><a></a></div>\n#{"</div>\n" * (count - 1)}"

      expect(through_the_editor("<p>a</p>#{written}<p>c</p>")).to eq("<p>a</p>\n#{divs}#{kept}<p>c</p>")
    end
  end

  # The step that reads the markup of a trusted role gives the list each start tag with its attributes. So
  # four b elements with different attributes stay in the list, and the fourth b end tag ends the svg
  # element. The section element is then an element of HTML, which the "/" does not end.
  it 'compares the start tags of formatting elements in markup that a script sets at the selection' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<p>w</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      editor.selection.setContent('<p><b a=1><b a=2><b a=3><b a=4></p>x</b></b></b><svg></b><section/>t</section>');
    JS

    expect(content).to include('<section>t</section>')
  end

  # A browser opens a b element again that the end tag of a paragraph ended. So the svg element stands in a
  # b element, and the b end tag ends it. In a table cell, a browser opens no such element again, and the
  # svg element stays open. An a start tag ends an open a element.
  it 'ends an svg element at the end tag of a formatting element that a browser opens again' do
    open_editor_as_writer
    bold = "<p><strong>x</strong></p>\n"
    html = "<section>t</section>\n"

    { '<p><b>x</p><svg></b>' => "#{bold}#{html}",
      '<p><b>x</p><svg><g></b>' => "#{bold}#{html}",
      '<p><b>x</p><table><td><svg></b>' => "#{bold}<section></section>\n<p>t</p>\n",
      '<a href="x">1<a href="y"><svg></a>' => "<p><a href=\"x\">1</a><a href=\"y\"></a></p>\n#{html}" }
      .each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<section/>t</section><p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # At text, a browser opens a formatting element again. So the b element stands around the table, and its
  # end tag ends no svg element in that table. A space in a table opens no element again. There, the svg
  # start tag opens the b element again in the table, and the b end tag ends the svg element.
  it 'opens a formatting element again at the text between two tags' do
    open_editor_as_writer
    bold = "<p><strong>x</strong></p>\n"
    script = '<script><!-- </script> -->X</script>'

    { 'y<table>' => "#{bold}<p>y</p>\n",
      ' <table>' => bold,
      '<table>' => "#{bold}<p>--&gt;X</p>\n",
      '<table> ' => "#{bold}<p>--&gt;X</p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p><p><b>x</p>#{markup}<svg></b>#{script}</svg></table><p>c</p>"))
        .to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # A browser reads a br end tag as a br start tag, and the characters of a CDATA section as text. At each
  # of them, it opens a formatting element again. So the b element is open in the foreignObject element,
  # whose end tag then ends nothing. The script element is an element of HTML.
  it 'opens a formatting element again at a br end tag and at the text of a CDATA section' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { '</br>' => "<br />\n<p>]]&gt;</p>\n", '<![CDATA[y]]>' => "<br />\n<![CDATA[y]]>\n<p>]]&gt;</p>\n" }
      .each do |markup, kept|
      written = "<svg><foreignObject><p><b></p>#{markup}</foreignObject>#{script}</svg>"

      expect(through_the_editor("<p>a</p>#{written}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # A template element with no start tag in it ignores a br end tag. So the tr start tag after that tag opens
  # a row in the template element. The tr end tag then ends the svg element in that row, and the section
  # element is an element of HTML.
  it 'ignores a br end tag in a template element with no start tag in it' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><template></br><tr><svg></tr><section/>t</section><p>c</p>'))
      .to eq("<p>a</p>\n<section>t</section>\n<p>c</p>")
  end

  # The step that reads a "/" before the end of a start tag reads the text of a CDATA section too. So the
  # section element is an element of HTML, which that "/" does not end.
  it 'reads a start tag with a "/" as HTML after the text of a CDATA section in a foreignObject element' do
    open_editor_as_writer
    markup = '<svg><foreignObject><p><b></p><![CDATA[y]]></foreignObject><section class="k"/>t</section></svg>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>"))
      .to eq("<p>a</p>\n<br />\n<![CDATA[y]]>\n<section class=\"k\">t</section>\n<p>c</p>")
  end

  # In a table outside a cell, white space opens no formatting element again. In a foreignObject element in
  # that table, it does. So the end tag of the foreignObject element ends nothing, and the script element is
  # an element of HTML. That element ends at its second end tag, and a save adds no "-->".
  it 'opens a formatting element again at white space in a foreignObject element in a table' do
    open_editor_as
    script = '<script><!--<script></script>a</script>'
    written = "<table><tr><svg><foreignObject><p><b></p> </foreignObject>#{script}</svg></table>"
    stored = "<svg><foreignobject><br /><strong> #{script}</strong></foreignobject></svg>"

    expect(through_the_editor("<p>a</p>#{written}<p>c</p>"))
      .to eq("<p>a</p>\n<p>#{stored}</p>\n<p><strong>c</strong></p>")
  end

  # A browser keeps three formatting elements with the same name and attributes in its list. So the list
  # does not hold the second b element here. The end tag of that element ends only it, and the first b
  # element stays open. The last b end tag then ends the svg element, and the script element is an element
  # of HTML.
  it 'ends only the current element at the end tag of a formatting element that the list does not hold' do
    open_editor_as_writer
    markup = '<b id="x"><b><b><b><b></b></b></b></b><svg></b><script><![CDATA[x</script>]]></script>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>"))
      .to eq("<p>a</p>\n<p><strong id=\"x\"></strong>]]&gt;</p>\n<p>c</p>")
  end

  # A browser compares two formatting elements by their name and attributes, and not by the text of their
  # start tags. So the list holds three of the four b elements, and the fourth b end tag ends no element. The
  # svg element stays open, and the script element is an element of svg. With four different values, the
  # list holds each b element, and that end tag ends the svg element.
  it 'compares the start tags of formatting elements as a browser reads them' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { '<b><b><b><B>' => "<p>x</p>\n", %(<b a=1><b a="1"><b a='1'><b A=1 >) => "<p>x</p>\n",
      '<b a=1><b a=2><b a=3><b a=4>' => "<p>x]]&gt;</p>\n" }.each do |tags, kept|
      expect(through_the_editor("<p>a</p><p>#{tags}</p>x</b></b></b><svg></b>#{script}</svg><p>c</p>"))
        .to eq("<p>a</p>\n<br />\n#{kept}<p>c</p>")
    end
  end

  # In a select element, an optgroup start tag ends the optgroup element before it. So 513 of them stay
  # below the limit of 512 open elements, and the script element after them is an element of svg.
  it 'ends an optgroup element at the next optgroup start tag in the list of the elements around an svg element' do
    open_editor_as_writer
    groups = '<optgroup><option>x' * 513
    stored = "<optgroup>\n<option>x</option>\n</optgroup>\n" * 513

    expect(through_the_editor("<p>a</p><select>#{groups}</select><svg><script><!-- </script> --><p>b</p></script>"))
      .to eq("<p>a</p>\n<select>\n#{stored}</select>\n<p>b</p>")
  end

  # The end tag of a form element ends no other element. An end tag ends no element behind an
  # annotation-xml element, behind a special element such as div, or behind an inner list. An end tag that
  # ends an element of the svg element ends no element around it.
  it 'keeps a script element of an svg element open at an end tag that a browser does not apply to it' do
    open_editor_as_writer

    { '<form><svg><script>x</form>S1</script></svg></form>' => "<form></form>\n",
      '<div><math><annotation-xml><script>x</div>S1</script></annotation-xml></math></div>' => "<div></div>\n",
      '<span><div><svg><script>x</span>S1</script></svg></div></span>' => "<div></div>\n",
      '<ul><li><ul><svg><script>x</li>S1</script></svg></ul></li></ul>' => "<ul>\n<li>\n<ul></ul>\n</li>\n</ul>\n",
      '<a><svg><a></a><script><![CDATA[x("</script>")]]></script></svg></a>' =>
        "<p><a></a></p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # A form end tag takes the form element off the list of the open elements, and the elements in it stay
  # open. A second a start tag does the same to the first a element. So a script element of svg in that
  # element stays open, and its text is no content.
  it 'keeps a script element of an svg element open when a tag takes an element under it off the list' do
    open_editor_as_writer

    { '<form><svg><script></form>x(1)</script></svg></form>' => "<form></form>\n",
      '<a><svg><script><foreignObject><a></a></foreignObject>x(2)</script></svg></a>' => "<p><a></a></p>\n" }
      .each do |markup, kept|
      expect(through_the_editor("<p>a</p><svg><foreignObject>#{markup}</foreignObject></svg><p>c</p>"))
        .to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  it 'keeps a script element of svg whole for a trusted role when a tag takes an element under it off the list' do
    open_editor_as
    markup = '<a><svg><script><foreignObject><a></a></foreignObject>x(2)</script></svg></a>'
    first = through_the_editor("<p>a</p><svg><foreignObject>#{markup}</foreignObject></svg><p>c</p>")

    expect(first).to eq("<p>a</p>\n<p><svg><foreignobject>#{markup}</foreignobject></svg></p>\n<p>c</p>")
    expect(through_the_editor(first)).to eq(first)
  end

  # The end tag of a table also ends a cell with its content. An end tag of a heading ends a heading of
  # another level.
  it 'ends a script element of an svg element at the end tag of a table or of a heading around it' do
    open_editor_as_writer
    table = "<table>\n<tbody>\n<tr>\n<td>&nbsp;</td>\n</tr>\n</tbody>\n</table>\n"

    { '<table><tbody><tr><td><svg><script>x</table><p>b</p></script>' => "#{table}<p>b</p>\n",
      '<h1><svg><script>x</h2><p>b</p></script>' => "<p>b</p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # An end tag of an HTML element around an svg element does not pass a desc element. So the script element
  # after it is still an element of svg, where a CDATA section holds no end tag.
  it 'ends no svg element at an end tag that comes in a desc element' do
    open_editor_as_writer
    markup = '<div><svg><desc></div></desc><script><![CDATA[x("</script>")]]></script></svg></div>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<div></div>\n<p>c</p>")
  end

  # In an element that holds HTML, such as desc, a browser opens no element for a body start tag. It opens
  # none for the start tag of a table part with no table. So the end tag of the desc element ends it, and the
  # script element after it is an element of svg. With a table in the desc element, the tr start tag opens a
  # row.
  it 'ends a script element of an svg element as a browser after a start tag that a browser ignores' do
    open_editor_as_writer
    script = '<script>1<!--</script>2--></script>'

    { "<svg><desc><tr></desc>#{script}</svg>" => '',
      "<svg><foreignObject><body><p>x</p></foreignObject>#{script}</svg>" => "<p>x</p>\n",
      "<math><mtext><html></mtext>#{script}</math>" => '',
      "<svg><desc><table><tr></desc>#{script}</svg>" => "<p>2--&gt;</p>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # The rules of a browser for the elements around an svg element also serve an element that holds HTML,
  # such as foreignObject. There, a start tag can end a p element, a list item, a heading or a link. The end
  # tag of the foreignObject element then ends it, and the script element after it is an element of svg.
  it 'follows the rules of a browser for the elements of HTML in an svg element' do
    open_editor_as_writer
    script = '<script><![CDATA[x</script>]]></script>'

    { '<svg><foreignObject><p>t<ul><li>b</li></ul></foreignObject>%s</svg>' => "<p>t</p>\n<ul>\n<li>b</li>\n</ul>\n",
      '<svg><foreignObject><li>a<li>b</li></foreignObject>%s</svg>' => "<ul>\n<li>a</li>\n<li>b</li>\n</ul>\n",
      '<svg><foreignObject><h1>a<h2>b</h2></foreignObject>%s</svg>' => "<h1>a</h1>\n<h2>b</h2>\n",
      '<svg><foreignObject><a href="x">1<a href="y">2</a></foreignObject>%s</svg>' =>
        "<p><a href=\"x\">1</a><a href=\"y\">2</a></p>\n",
      '<svg><foreignObject><h1>x</h2></foreignObject>%s</svg>' => "<h1>x</h1>\n",
      '<svg><desc><p>t<ul></ul></desc>%s</svg>' => "<p>t</p>\n<ul></ul>\n",
      '<math><mi><p>t<ul></ul></mi>%s</math>' => "<p>t</p>\n<ul></ul>\n" }.each do |markup, kept|
      expect(through_the_editor("<p>a</p>#{format(markup, script)}<p>c</p>")).to eq("<p>a</p>\n#{kept}<p>c</p>")
    end
  end

  # An end tag ends no element behind a special element such as div, also in a foreignObject element. So the
  # span element stays open there, and the end tag of the foreignObject element ends nothing. The script
  # element is then an element of HTML, which ends at the first end tag.
  it 'keeps an element of HTML open in an svg element at an end tag that a browser does not apply to it' do
    open_editor_as_writer
    markup = '<svg><foreignObject><span><div></span></foreignObject><script><![CDATA[x</script>]]></script></svg>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<div></div>\n<p>]]&gt;</p>\n<p>c</p>")
  end

  # After the end tag of such a foreignObject element, a start tag is a tag of svg again. There, a "/"
  # before the end of the start tag ends the element, so the text after it stays outside.
  it 'reads the tags after the end tag of a foreignObject element as tags of svg' do
    open_editor_as_writer
    markup = '<svg><foreignObject><p>x<div>y</div></foreignObject><section/>t</section></svg>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>"))
      .to eq("<p>a</p>\n<p>x</p>\n<div>y</div>\n<section></section>\n<p>t</p>\n<p>c</p>")
  end

  # In a table, the start tag of a row ends each element up to that table, also a math element with its
  # script element. So the script element ends at that tag, and the content after it shows.
  it 'ends a script element of a math element at a table part of a table in a foreignObject element' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><svg><foreignObject><table><math><script><mi><i><tr>S1</script>S2<p>c</p>'))
      .to eq("<p>a</p>\n<p>S1S2c</p>")
  end

  # The end tag of a table cell also ends an svg element with an open desc element. So "<![CDATA[" after
  # the table starts no CDATA section, and the content gets no end of a section.
  it 'adds no end of a CDATA section after a table cell that ends an svg element' do
    open_editor_as
    table = "<table>\n<tbody>\n<tr>\n<td><svg><desc></desc></svg></td>\n</tr>\n</tbody>\n</table>"

    expect(through_the_editor('<p>a</p><table><tr><td><svg><desc></td></tr></table><![CDATA[x>b'))
      .to eq("<p>a</p>\n#{table}\n<!--[CDATA[x-->\n<p>b</p>")
  end

  # The end tag of a template element ends each element in it, also behind a foreignObject element. The start
  # tag of a table cell in a desc element ends the svg element of the cell before it. So "<![CDATA[" after
  # them starts no CDATA section, and the content gets no end of a section.
  it 'adds no end of a CDATA section after a tag that ends an svg element with an element that holds HTML' do
    open_editor_as
    cells = "<td><svg><desc></desc></svg></td>\n<td>x</td>\n<!--[CDATA[y--></tr>"

    expect(through_the_editor('<p>a</p><template><svg><foreignObject></template><![CDATA[y>b'))
      .to eq("<p>a</p>\n<p><template><svg><foreignobject></foreignobject></svg></template>&lt;![CDATA[y&gt;b</p>")
    expect(through_the_editor('<p>a</p><table><tbody><tr><td><svg><desc><td>x</td><![CDATA[y>b'))
      .to eq("<p>a</p>\n<p>b</p>\n<table>\n<tbody>\n<tr>\n#{cells}\n</tbody>\n</table>")
  end

  # Chrome keeps 512 open elements at most. Past that number, the search stops, and a script element ends
  # as an element of HTML.
  it 'ends a script element as an element of HTML past 512 open elements of an svg element' do
    open_editor_as_writer
    markup = "<svg>#{'<g>' * 513}<script><!-- </script> --><p>b</p></script>"

    expect(through_the_editor("<p>a</p>#{markup}")).to eq("<p>a</p>\n<p>--&gt;</p>\n<p>b</p>")
  end

  # A stray end tag makes the editor search the list of the open elements around an svg element. Past
  # 1,000,000 elements read, the search stops, as past 512 open elements.
  it 'ends a script element as an element of HTML past the limit for the searches of the open elements' do
    open_editor_as_writer
    table = "<table>\n<tbody>\n<tr>\n<td>&nbsp;</td>\n</tr>\n</tbody>\n</table>\n"
    script = '<svg><script><!-- </script> --><p>b</p></script>'
    markup = ->(tags) { "<p>a</p><b><table><tr><td>#{'<i>' * 500}#{'</b>' * tags}#{script}" }

    expect(through_the_editor(markup.call(1900))).to eq("<p>a</p>\n#{table}<p>b</p>")
    expect(through_the_editor(markup.call(2100))).to eq("<p>a</p>\n#{table}<p>--&gt;</p>\n<p>b</p>")
  end

  # Past 512 open elements of HTML around an svg element, the search stops too.
  it 'ends a script element as an element of HTML past 512 open elements around an svg element' do
    open_editor_as_writer
    script = '<svg><script><!-- </script> --><p>b</p></script>'
    stored = ->(text) { "<p>a</p>\n#{"<div>\n" * 511}<div></div>\n#{text}<p>b</p>\n#{"</div>\n" * 510}</div>" }

    expect(through_the_editor("<p>a</p>#{'<div>' * 512}#{script}")).to eq(stored.call(''))
    expect(through_the_editor("<p>a</p>#{'<div>' * 513}#{script}")).to eq(stored.call("<div>--&gt;</div>\n"))
  end

  # Chrome drops a NUL character in the content of HTML, so it opens no b element again at that character.
  # The b end tag then ends the svg element, and a browser reads a script of HTML. Before, the editor read
  # that character as text, and the editor of a role that is not trusted dropped text that a page shows.
  it 'reads a NUL character between two tags as no text' do
    open_editor_as_writer

    stored = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), nul = String.fromCharCode(0);
        editor.setContent('<p><b>x</p>' + nul + '<table><svg></b><script><!-- </script> -->X</script></svg></table><p>c</p>');
        return editor.getContent();
      })()
    JS
    expect(stored).to eq("<p><strong>x</strong></p>\n<br />\n<p>--&gt;X</p>\n<p>c</p>")
  end

  # A "/" at the end of a value with no quotes is a part of that value. So the start tag ends no element.
  it 'reads a "/" at the end of a value with no quotes as a part of that value in a script start tag' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><svg><script a=b/>x</script></svg><p>c</p>')).to eq("<p>a</p>\n<p>c</p>")
  end

  # TinyMCE reads "<script" before a character such as U+000B as a script start tag. For a browser, that
  # tag has another name, and "<!x <script>" is a comment.
  it 'keeps the rule of TinyMCE for a tag that only TinyMCE reads as a script start tag' do
    open_editor_as_writer

    expect(through_the_editor("<p>a</p><script\u000b>x</scripts><p>b</p>")).to eq("<p>a</p>\n<p>b</p>")
    expect(through_the_editor('<p>a</p><!x <script>b</scripts>c</script><p>d</p>'))
      .to eq("<p>a</p>\n<p>&lt;!x c</p>\n<p>d</p>")
  end

  # A browser changes only the letters A to Z of a tag name to lower case. So a name with the Kelvin sign
  # (U+212A) is no strike element, and the svg element with its script element stays open.
  it 'reads a tag name with a letter that is not ASCII as a browser reads it' do
    open_editor_as_writer
    markup = "<svg><stri\u212Ae><script><!-- </script> --></script></svg>"

    expect(through_the_editor("<p>a</p>#{markup}<p>b</p>")).to eq("<p>a</p>\n<p>&lt;stri\u212Ae&gt;</p>\n<p>b</p>")
  end

  it 'reads each of two script elements with a CDATA section in one content' do
    open_editor_as_writer
    markup = '<svg><script><![CDATA[a("</script>")]]></script></svg><script><![CDATA[b</script>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>c</p>")
  end

  # A browser reads a ">" in a quoted value of an end tag as a part of that value.
  it 'reads the whole end tag of a script element' do
    open_editor_as_writer

    ['<script>x</script b=">">', '<script>x</script b="<svg>"><script><![CDATA[y</script>'].each do |markup|
      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n<p>c</p>")
    end
  end

  # TinyMCE writes end tags after the content. In an open comment or CDATA section of an svg element, a
  # browser reads those tags as text.
  it 'stores no end tag in a comment or a CDATA section that the content of a trusted role ends in' do
    open_editor_as

    { '<svg><script><![CDATA[ x </script><p>b</p>' =>
        '<svg><script> x &lt;/script&gt;&lt;p&gt;b&lt;/p&gt;</script></svg>',
      '<svg><script><!-- x' => '<svg><script><!-- x--></script></svg>',
      '<svg><!--x-' => '<svg><!--x--></svg>', '<svg><!--x--!' => '<svg><!--x--></svg>' }.each do |markup, stored|
      first = through_the_editor("<p>a</p>#{markup}")

      expect(first).to eq("<p>a</p>\n<p>#{stored}</p>")
      expect(through_the_editor(first)).to eq(first)
    end
  end

  # At the end of the content, a browser reads "</" as text.
  it 'keeps the text "</" at the end of content in an svg element for a trusted role' do
    open_editor_as

    expect(through_the_editor('<p>a</p><svg><text>b</')).to eq("<p>a</p>\n<p><svg><text>b&lt;/</text></svg></p>")
  end

  # TinyMCE reads the content of a role that is not trusted with its own rules. Without an end of the
  # section, TinyMCE removes the script element and the onerror attribute. A style element of svg ends where a
  # browser ends it. The comment in it has no end, so the element goes up to the end of the content. The
  # editor removes the paragraph after it with the element. A page does not show that paragraph.
  it 'adds no end to an open comment or CDATA section in the content of a role that is not trusted' do
    open_editor_as_writer

    { '<svg><!--x' => '<p>&lt;!--x</p>', '<svg><![CDATA[x' => '<p>&lt;![CDATA[x</p>',
      '<svg><![CDATA[><script>x()</script><img src="x" onerror="y()">' =>
        '<p>&lt;![CDATA[&gt;<img src="x" /></p>',
      '<p>a</p><svg><style><!--x</style></svg><p>c</p>' => '<p>a</p>' }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
    end
  end

  # A browser reads each character after a plaintext start tag as text, and no tag ends that element. The
  # editor stores that text in a pre element, which a browser shows in the same way. So the content ends in
  # no comment of an svg element, and a page shows no plaintext end tag as text.
  it 'stores the text after a plaintext start tag in a pre element' do
    open_editor_as

    { '<plaintext>y<b>z' => '<pre>y&lt;b&gt;z</pre>',
      '<plaintext class="k">a &amp; b</plaintext><p>c</p>' =>
        '<pre class="k">a &amp;amp; b&lt;/plaintext&gt;&lt;p&gt;c&lt;/p&gt;</pre>',
      '<plaintext><svg><script><!--x' => '<pre>&lt;svg&gt;&lt;script&gt;&lt;!--x</pre>' }.each do |markup, stored|
      first = through_the_editor("<p>a</p>#{markup}")

      expect(first).to eq("<p>a</p>\n#{stored}")
      expect(through_the_editor(first)).to eq(first)
    end
  end

  # Before, the editor of that role removed the plaintext tag, and the text after it became markup.
  it 'stores the text after a plaintext start tag in a pre element for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><plaintext>y<script>alert(1)</script><b>z'))
      .to eq("<p>a</p>\n<pre>y&lt;script&gt;alert(1)&lt;/script&gt;&lt;b&gt;z</pre>")
  end

  # TinyMCE permits no pre element directly in a table element. For a role that is not trusted, it writes the
  # text of such an element in a p element, on one line. A pre element that an author writes there gets the
  # same rule.
  it 'stores the text after a plaintext start tag in a table element as TinyMCE stores a pre element there' do
    open_editor_as_writer

    ['<table><plaintext>y<b>z', '<table><pre>y&lt;b&gt;z</pre></table>'].each do |markup|
      expect(through_the_editor(markup)).to eq('<p>y&lt;b&gt;z</p>')
    end
  end

  # A browser ignores a line feed directly after a pre start tag, and keeps it after a plaintext start tag.
  it 'keeps the lines of the text after a plaintext start tag' do
    open_editor_as

    expect(through_the_editor("<p>a</p><plaintext>\ny\n  z")).to eq("<p>a</p>\n<pre>\n\ny\n  z</pre>")
  end

  it 'stores no marker of TinyMCE for an insert with a plaintext element' do
    open_editor_as

    insert_markup('<p>a</p><plaintext>y<b>z')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq("<p>w</p>\n<p>a</p>\n<pre>y&lt;b&gt;zX</pre>")
  end

  # A browser reads the text after a plaintext start tag in a template element too. It reads a carriage return
  # in that text as a line feed, and a NUL character as U+FFFD. A plaintext element of svg before the tag is
  # no element of HTML.
  it 'stores the text after a plaintext start tag as a browser reads it' do
    open_editor_as

    { '<template><plaintext>q<b>r' => "<p><template>\n<pre>q&lt;b&gt;r</pre>\n</template></p>",
      '<svg><plaintext></plaintext></svg><p>c</p><plaintext>y<b>z' =>
        "<p><svg><plaintext></plaintext></svg></p>\n<p>c</p>\n<pre>y&lt;b&gt;z</pre>",
      "<plaintext>k\r\nl\rm" => "<pre>k\nl\nm</pre>",
      "<plaintext>k\u0000l" => "<pre>k\uFFFDl</pre>" }.each do |markup, stored|
      expect(through_the_editor("<p>a</p>#{markup}")).to eq("<p>a</p>\n#{stored}")
    end
  end

  # A form element gives a control as a property under the name of the control, and a canvas element has a
  # "content" property. Before, the search for the plaintext element read such a property, and found no element.
  it 'stores the text after a plaintext start tag in a form or a canvas element in a pre element' do
    open_editor_as

    { '<form><textarea name="content"></textarea><plaintext>y<b>z' =>
        "<form><textarea name=\"content\"></textarea>\n<pre>y&lt;b&gt;z</pre>\n</form>",
      '<form><input name="nextElementSibling" /></form><plaintext>y<b>z' =>
        "<form><input name=\"nextElementSibling\" type=\"text\" /></form>\n<pre>y&lt;b&gt;z</pre>",
      '<form><div><input name="firstElementChild" /></div><plaintext>y<b>z' =>
        "<form>\n<div><input name=\"firstElementChild\" type=\"text\" /></div>\n<pre>y&lt;b&gt;z</pre>\n</form>",
      '<canvas><plaintext>y<b>z' => "<canvas>\n<pre>y&lt;b&gt;z</pre>\n</canvas>" }.each do |markup, stored|
      expect(through_the_editor("<p>a</p>#{markup}")).to eq("<p>a</p>\n#{stored}")
    end
  end

  # A browser can read a quote in the name of an attribute, and the editor of a trusted role keeps that name.
  # That editor writes such a name after the other names.
  it 'gives the pre element an attribute name with a quote for a trusted role' do
    open_editor_as

    expect(through_the_editor('<p>a</p><plaintext a"class="k" title="t">y'))
      .to eq("<p>a</p>\n<pre title=\"t\" a\"class=\"k\">y</pre>")
  end

  # TinyMCE reads another attribute from a name with a quote, here a class attribute.
  it 'gives the pre element no attribute name with a quote for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><plaintext a"class="k" title="t">y'))
      .to eq("<p>a</p>\n<pre title=\"t\">y</pre>")
  end

  # TinyMCE reads the content of a noscript element of svg as text. At a save, it wrote each character
  # reference in that text as its character. So the text of a pre element became markup there: here a script
  # element. A save of a trusted role now keeps that text as written, so the text goes into a pre element.
  it 'stores the text after a plaintext start tag in a noscript element of an svg element in a pre element' do
    open_editor_as
    pre = '<pre>&lt;b&gt;t&lt;/b&gt;&lt;script&gt;x()&lt;/script&gt;</pre>'

    first = through_the_editor('<p>a</p><svg><noscript><foreignObject><plaintext><b>t</b><script>x()</script>')

    expect(first).to eq("<p>a</p>\n<p><svg><noscript><foreignObject>#{pre}</foreignObject></noscript></svg></p>")
    expect(through_the_editor(first)).to eq(first)
  end

  # The parser of the inert document is slow for markup with many formatting elements to open again. Past 100
  # such elements with no end tag, the editor does not read the text after the tag in that document. TinyMCE
  # then reads that text as markup, as before.
  it 'reads the text after a plaintext start tag as text with up to 100 formatting elements with no end tag' do
    open_editor_as_writer
    open_bold = ->(count) { (1..count).map { |number| "<p><b class=\"c#{number}\">x</p>" }.join }

    expect(through_the_editor("#{open_bold.call(100)}<plaintext>y<b>z")).to end_with("\n<pre>y&lt;b&gt;z</pre>")
    expect(through_the_editor("#{open_bold.call(101)}<plaintext>y<b>z")).to end_with("\n<p>y<strong>z</strong></p>")
  end

  # For a trusted role, the parser of the editor makes a pre element of the plaintext element that TinyMCE
  # reads then. A browser opens the b elements again in that element.
  it 'stores a pre element for a trusted role past 100 formatting elements with no end tag' do
    open_editor_as
    open_bold = (1..101).map { |number| "<p><b class=\"c#{number}\">x</p>" }.join

    stored = through_the_editor("#{open_bold}<plaintext>y<b>z")

    expect(stored).to include('<pre>').and include('y<strong>z</strong>')
    expect(stored).not_to include('plaintext')
  end

  # A title element of svg holds HTML. So a plaintext tag in it starts text, also at a caret in an svg element.
  # Before, the search for that tag read with no element around the caret, and the insert stopped with an error.
  it 'stores the text after a plaintext start tag in a title element that goes in at a caret in an svg element' do
    open_editor_as

    expect(put_at_caret('<p><svg><g>ab</g></svg></p>', 'g', '<title><plaintext>x</plaintext></title>'))
      .to eq('<p><svg><g>a<title><pre>x&lt;/plaintext&gt;&lt;/title&gt;</pre></title>|b</g></svg></p>')
  end

  # The paste plugin parses a paste, and writes its markup again with an end tag for the plaintext element.
  # Before, that end tag and the tags that TinyMCE wrote again became the text of the pre element. A character
  # reference in the text after a plaintext start tag is text too.
  it 'stores the text after a plaintext start tag of a paste in a pre element' do
    open_editor_as

    expect(paste("<p>a</p><plaintext>y<b>z\n  &amp q")).to eq([])
    expect(content).to eq("<p>written</p>\n<p>a</p>\n<pre>y&lt;b&gt;z\n  &amp;amp q</pre>")
  end

  # Before, the paste of that role lost the plaintext tag, and the text after it became markup.
  it 'stores the text after a plaintext start tag of a paste in a pre element for a role that is not trusted' do
    open_editor_as_writer

    expect(paste('<p>a</p><plaintext>y<b>z')).to eq([])
    expect(content).to eq("<p>written</p>\n<p>a</p>\n<pre>y&lt;b&gt;z</pre>")
  end

  # A browser writes an end tag for each element that it copies. The clipboard of some systems also puts the
  # markup in a wrapper, and the paste plugin removes that wrapper after the editor reads the markup. Before,
  # the pre element got that end tag and the end of the wrapper as text.
  it 'ends the text of a pasted plaintext element before the end tag that a copy writes' do
    open_editor_as_writer
    wrapper = ["<html>\r\n<body>\r\n<!--StartFragment-->", "<!--EndFragment-->\r\n</body>\r\n</html>"]

    expect(paste("#{wrapper[0]}<p>a</p><plaintext>x<b>y</plaintext>#{wrapper[1]}")).to eq([])
    expect(content).to eq("<p>written</p>\n<p>a</p>\n<pre>x&lt;b&gt;y</pre>")
  end

  # Only the last plaintext end tag is such a tag, with the end tags of the elements around it. An end tag
  # before it is text of the element.
  it 'keeps a plaintext end tag in the text of a pasted plaintext element' do
    open_editor_as

    expect(paste("<p>a</p><div><plaintext>x</plaintext>\n</b></plaintext></div>")).to eq([])
    expect(content).to eq("<p>written</p>\n<p>a</p>\n<div>\n<pre>x&lt;/plaintext&gt;\n&lt;/b&gt;</pre>\n</div>")
  end

  # TinyMCE reads "</style" before a no-break space as an end tag, and a browser reads the text of the style
  # element there. So only TinyMCE reads this plaintext start tag. Before, the document of the editor read
  # the marker of the insert as text of the plaintext element. The next insert then went to another place.
  it 'makes a pre element of a plaintext element that only TinyMCE reads in an insert' do
    open_editor_as

    insert_markup("<style></style\u00a0><plaintext>y</style>")
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq("<p>w<style></style>\n</p>\n<pre>yX</pre>")
  end

  # TinyMCE writes a no-break space into an empty pre element, and a plaintext element with no text shows
  # nothing.
  it 'drops a plaintext start tag with no text after it' do
    open_editor_as

    expect(through_the_editor('<p>a</p><plaintext>')).to eq('<p>a</p>')
  end

  # A page reads the content of a noscript element as text, so the first plaintext tag is no element. That
  # text can hold each tag, also an end tag of another element with raw text.
  it 'reads a plaintext tag in a noscript element as text' do
    open_editor_as

    ['<noscript><plaintext></noscript>', '<noscript></xmp><plaintext></noscript>'].each do |markup|
      expect(through_the_editor("#{markup}<p>a</p><plaintext>y")).to eq("#{markup}\n<p>a</p>\n<pre>y</pre>")
    end
  end

  # In an svg element, a plaintext element is an element of svg, and an end tag ends it.
  it 'keeps a plaintext element of an svg element' do
    open_editor_as

    expect(through_the_editor('<svg><plaintext>y</plaintext></svg><p>c</p>'))
      .to eq("<p><svg><plaintext>y</plaintext></svg></p>\n<p>c</p>")
  end

  # A browser reads "<!", and "</" before a digit, as the start of a comment that ends at ">".
  it 'ends an open comment with no "--" at an insert in an svg element' do
    open_editor_as

    { '<svg><!x' => '<svg><!--x--></svg>', '<svg></3' => '<svg><!--3--></svg>',
      '<svg><script><!x' => '<svg><script><!--x--></script></svg>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  # TinyMCE reads a comment with no "--", such as "<!x>", as text. Before, the editor added only ">" to such a
  # comment. After a text, a page then showed "<!x>".
  it 'stores an open comment with no "--" after a text as a comment with "--"' do
    open_editor_as

    { '<svg><g>x<!y' => '<svg><g>x<!--y--></g></svg>',
      '<svg><foreignObject><p>q</1' =>
        '<svg><foreignobject><p>q<!--1--></p></foreignobject></svg>' }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq("<p>#{stored}</p>")
    end
  end

  # The marker of TinyMCE ends an element of svg. Before, the caret text stayed in the g element. The textarea
  # element was then an element of HTML for a browser, and the two added end tags showed as its text.
  it 'takes the caret text out of an svg element when an element with raw text gets the ends of its elements' do
    open_editor_as

    insert_markup('<svg><g>{$caret}</g><textarea><desc><b>t')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>w<svg><g></g><textarea><desc><b>t</b></desc></textarea></svg>X</p>')
  end

  # Outside an svg element, TinyMCE reads an open comment as text, and the editor stores that text. A browser
  # reads a comment there.
  it 'adds no end to an open comment after an svg element' do
    open_editor_as

    expect(through_the_editor('<svg></svg><p>a<!--x')).to eq("<p><svg></svg></p>\n<p>a&lt;!--x</p>")
  end

  # A setup function of a plugin can set content before TinyMCE makes the schema of the editor.
  it 'raises no error when a setup function sets content with an svg element' do
    open_editor_as
    page.execute_script(<<~JS)
      tinymce_global_settings.setups.early = function (editor) {
        if (editor.id !== 'early') return;
        try {
          window.earlyContent = editor.setContent('<svg><script>x</script></svg>');
        } catch (error) {
          window.earlyContent = String(error);
        }
      };
      $('body').append('<textarea id="early"></textarea>');
      tinymce.init(cama_get_tinymce_settings({ selector: '#early' }));
    JS
    wait_for_editor('early')

    expect(page.evaluate_script('window.earlyContent')).to eq('<svg><script>x</script></svg>')
  end

  # The editor removes the second of two attributes with one name from a tag, but not from the text of a
  # script element.
  it 'keeps a tag with two attributes of one name in the text of a script element' do
    open_editor_as
    markup = '<script><!--<script></script><i title="a" title="b">--></script>'

    expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq("<p>a</p>\n#{markup}\n<p>c</p>")
  end

  it 'lists the whole script element of a paste as one item in the dialog box, and removes or keeps it whole' do
    open_editor_as

    expect(paste("<p>a</p>#{script}<p>c</p>", choice: 'remove')).to eq([script])
    expect(content).to eq("<p>written</p>\n<p>a</p>\n<p>c</p>")

    expect(paste("<p>a</p>#{script}<p>c</p>", choice: 'keep')).to eq([script])
    expect(content).to include(script)
  end

  it 'keeps a tag with two attributes of one name in the text of a script element of a paste' do
    open_editor_as
    markup = '<script><!--<script></script><i title="a" title="b">--></script>'

    expect(paste("<p>a</p>#{markup}<p>c</p>", choice: 'keep')).to eq([markup])
    expect(content).to include(markup)
  end

  # The editor of this role stores no script element. So the author loses nothing, and no dialog box opens.
  it 'removes the whole script element of a paste for a role that is not trusted' do
    open_editor_as_writer

    expect(paste("<p>a</p>#{script}<p>c</p>")).to eq([])
    expect(content).to eq("<p>written</p>\n<p>a</p>\n<p>c</p>")
  end

  # TinyMCE puts a marker for the caret after an insert. One end tag does not end such a script element, so
  # the marker became text of the script.
  it 'stores no marker of TinyMCE after an insert that ends in a script element with no end tag' do
    open_editor_as

    ['<script><!--<script>x', '<script><!--<script>x</script>', '<script><!--x',
     '<svg><script><!--x', '<svg><script><!--<script>x', '<svg><script><!-- x </script>',
     '<math><script><!--x'].each do |markup|
      insert_markup(markup)
      expect(content).to include(markup)
      expect(content).not_to include('mce_marker')
    end
  end

  # A browser ignores the end tag of a script element of svg while an element of HTML is open in it. So
  # such an insert also gets the end tags of those elements. Without them, the editor loses an empty p
  # element that the insert ends in.
  it 'ends the elements that are open in a script element of an svg element at an insert' do
    open_editor_as

    insert_markup('<svg><script><desc><p>')
    expect(content).to eq('<p>w<svg><script><desc><p></p></desc></script></svg></p>')
  end

  # A div start tag ends an open p element. So the end tags that the insert gets hold no end tag of that p
  # element. A browser makes an empty paragraph of such an end tag.
  it 'adds no end tag for a p element that a start tag ended in a script element of an svg element' do
    open_editor_as

    insert_markup('<svg><script><desc><p>x<div>y')
    expect(content).to eq('<p>w<svg><script><desc><p>x</p><div>y</div></desc></script></svg></p>')
  end

  it 'raises no error for such an insert in the editor of a role that is not trusted' do
    open_editor_as_writer

    insert_markup('<svg><script><title><b>x')
    expect(content).to eq('<p>w</p>')
  end

  # A browser drops a tag that an insert ends in, and reads an open comment up to the end of the insert. An
  # element of HTML with raw text, such as textarea, takes each character after its start tag as text. With no
  # end for them, the script element had no end, and the insert stopped with an error.
  # - A tag with a first quote and no second one goes up to the end of the insert, also past a ">".
  # - The end tag of a textarea element can be such a tag.
  # - At the text after the last tag, a browser opens a b element again, which then needs its end tag.
  it 'raises no error for an insert that ends in an open tag, comment or element in a script element of svg' do
    open_editor_as_writer

    ['<svg><script>a<a href="', '<svg><script><foreignObject><textarea>x', '<svg><script><title><b><!--x',
     '<svg><script><foreignObject><plaintext>x', '<svg><script>a{$caret}<a href="', '<svg><script><a href="x>y',
     '<svg><script><foreignObject><textarea>x</textarea x="', '<svg><script><foreignObject><p><b>x</p>y']
      .each do |markup|
      insert_markup(markup)
      expect(content).to eq('<p>w</p>')
    end
  end

  # In an element of svg such as video, a browser reads an added end tag as a part of an open token. That
  # token is a comment, a CDATA section or a tag. The content of a role that is not trusted gets no end for
  # those. Before, the element stayed open for TinyMCE. The insert then stored the marker of TinyMCE, or
  # stopped with an error.
  it 'stores no marker of TinyMCE for an insert that ends in an open comment in an element with raw text of svg' do
    open_editor_as_writer

    { '<svg><video><!--' => '<p>w<video width="300" height="150"><!--</video></p>',
      '<svg><audio><![CDATA[' => '<p>w<audio><![CDATA[</audio></p>',
      '<svg><video><a b="' => '<p>w<video width="300" height="150"><a b="</video></p>',
      '<svg><video><a b' => '<p>w<video width="300" height="150"><a b</video></p>',
      '<svg><xmp><!--' => '<p>w</p>', '<math><noembed><![CDATA[x' => '<p>w</p>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq(stored)
    end
  end

  # The editor of a trusted role stores what a browser reads of such an insert. That editor drops a tag that
  # the insert ends in, and stores "</" as text. Each open comment and element gets its end. The text of a
  # plaintext element goes into a pre element.
  it 'ends an insert in a script element of svg as a browser reads it for a trusted role' do
    open_editor_as

    { '<svg><script>a<a href="' => '<svg><script>a</script></svg>',
      '<svg><script>a<a title="1>2' => '<svg><script>a</script></svg>',
      '<svg><script>a<?x' => '<svg><script>a</script></svg>',
      '<svg><script><g>a</' => '<svg><script><g>a&lt;/</g></script></svg>',
      '<svg><script><foreignObject><textarea>x' =>
        '<svg><script><foreignObject><textarea>x</textarea></foreignObject></script></svg>',
      '<svg><script><foreignObject><textarea>x</textarea x="' =>
        '<svg><script><foreignObject><textarea>x</textarea></foreignObject></script></svg>',
      '<svg><script><foreignObject><textarea>x</textarea' =>
        '<svg><script><foreignObject><textarea>x&lt;/textarea</textarea></foreignObject></script></svg>',
      '<svg><script><foreignObject><script>x' =>
        '<svg><script><foreignObject><script>x</script></foreignObject></script></svg>',
      '<svg><script><foreignObject><b><!--x' =>
        '<svg><script><foreignObject><b><!--x--></b></foreignObject></script></svg>',
      '<svg><script><foreignObject><plaintext>x' =>
        '<svg><script><foreignObject><pre>x</pre></foreignObject></script></svg>',
      '<svg><title><script>x' => '<svg><title><script>x</script></title></svg>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  it 'stores the same content at a second save when the content of a trusted role ends in such a script element' do
    open_editor_as

    { '<svg><script><g>a<b' => '<svg><script><g>a</g></script></svg>',
      '<svg><script><foreignObject><p><b></p>x' =>
        '<svg><script><foreignObject><p><b></b></p><b>x</b></foreignObject></script></svg>',
      '<svg><script><foreignObject><script>x' =>
        '<svg><script><foreignObject><script>x</script></foreignObject></script></svg>' }.each do |markup, stored|
      first = through_the_editor("<p>a</p>#{markup}")

      expect(first).to eq("<p>a</p>\n<p>#{stored}</p>")
      expect(through_the_editor(first)).to eq(first)
    end
  end

  # The text {$caret} tells TinyMCE where to put its marker. TinyMCE can put no marker in a script element of
  # svg with no end. It can put none in an open comment or CDATA section of an svg element. So that text
  # leaves the insert.
  it 'stores no marker of TinyMCE for an insert with the caret text in an svg element' do
    open_editor_as

    { '<svg><script><![CDATA[x{$caret}' => '<svg><script>x</script></svg>',
      '<svg><!--x{$caret}' => '<svg><!--x--></svg>',
      '<svg><style>a<!-- c{$caret}' => '<svg><style>a<!-- c--></style></svg>',
      '<svg><script>a{$caret}<a href="' => '<svg><script>a</script></svg>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  # Before the part with no end, the caret text stays in the insert, and TinyMCE puts its marker there. So
  # the next insert goes to that place. The first insert still gets the missing ends.
  it 'adds the missing ends to an insert with the caret text before the part with no end' do
    open_editor_as

    { 'a{$caret}<svg><script><!--x' => 'aX<svg><script><!--x--></script></svg>',
      '{$caret}<svg><script><![CDATA[x' => 'X<svg><script>x</script></svg>',
      'q{$caret}<svg><script><a title="x' => 'qX<svg><script></script></svg>',
      'a{$caret}<svg><!--x' => 'aX<svg><!--x--></svg>' }.each do |markup, stored|
      insert_markup(markup)
      page.execute_script("tinymce.get('post_content').insertContent('X')")
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  # The editor of a role that is not trusted adds no end to an open comment of an svg element. So the caret
  # text stays in the insert there, and the next insert goes to that place.
  it 'keeps the caret text in an open comment of an svg element for a role that is not trusted' do
    open_editor_as_writer

    insert_markup('<svg><!--ab{$caret}cd')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>w&lt;!--abXcd</p>')
  end

  # A browser reads markup that goes in at the caret with the rules of the element at the caret. In a g
  # element of svg, it reads a comment in a style element, and an end tag in that comment ends no element.
  # Before, the editor read such markup with the rules of HTML. The comment then took the marker of TinyMCE,
  # and the insert stopped with a TypeError.
  it 'ends a comment of an insert at a caret in an svg element where a browser ends it' do
    open_editor_as
    style = '<p><svg><g>a<style>x<!--y</style>z--></style>|b</g></svg></p>'
    textarea = '<p><svg><g>a<textarea><!--</textarea>--></textarea>|b</g></svg></p>'

    %w[insert paste set].each do |how|
      expect(put_at_caret('<svg><g>ab</g></svg>', 'g', '<style>x<!--y</style>z', how)).to eq(style)
      expect(put_at_caret('<svg><g>ab</g></svg>', 'g', '<style>x<!--y</style>z--></style>', how)).to eq(style)
      expect(put_at_caret('<svg><g>ab</g></svg>', 'g', '<textarea><!--</textarea>', how)).to eq(textarea)
    end
    expect(put_at_caret('<svg><text>ab</text></svg>', 'text', '<style>x<!--y</style>z'))
      .to eq('<p><svg><text>a<style>x<!--y</style>z--></style>|b</text></svg></p>')
  end

  # At such a caret, a browser drops a tag with no end and "<?". It reads an open comment or CDATA section
  # up to the end of the insert. Before, a tag with no end took the marker of TinyMCE, and the editor stored
  # U+200B.
  it 'stores no marker of TinyMCE for an insert with no end at a caret in an svg or math element' do
    open_editor_as

    { ['<svg><g>ab</g></svg>', 'g'] => '<p><svg><g>a%sb</g></svg></p>',
      ['<svg><text>ab</text></svg>', 'text'] => '<p><svg><text>a%sb</text></svg></p>',
      ['<p><math><mi>ab</mi></math></p>', 'mi'] => '<p><math><mi>a%sb</mi></math></p>' }.each do |caret, stored|
      expect(put_at_caret(*caret, '<a b="')).to eq(format(stored, '|'))
      expect(put_at_caret(*caret, '<?pi')).to eq(format(stored, '|'))
      expect(put_at_caret(*caret, '<!--open')).to eq(format(stored, '<!--open-->|'))
      expect(put_at_caret(*caret, '<![CDATA[open')).to eq(format(stored, '<![CDATA[open]]>|'))
    end
  end

  # A browser reads an insert as a part of a document. There, an end tag ends no element around the caret,
  # so the style element after "</svg>" is still an element of svg.
  it 'ends no element around the caret at an end tag of an insert' do
    open_editor_as

    %w[insert paste set].each do |how|
      expect(put_at_caret('<svg><g>ab</g></svg>', 'g', '</svg><style>x<!--y</style>z', how))
        .to eq('<p><svg><g>a<style>x<!--y</style>z--></style>|b</g></svg></p>')
      expect(put_at_caret('<svg><g>ab</g></svg>', 'g', '</g><title><!--t</title>', how))
        .to eq('<p><svg><g>a<title><!--t</title>--></title>|b</g></svg></p>')
    end
  end

  # A page moves a p element out of an svg element, and reads each element after it as HTML. There, the
  # content of a script, style or textarea element is text. Before, the editor read that content with the
  # rules of svg, and cut it at a tag.
  it 'keeps the text of a script, style or textarea element after an element that leaves an svg element' do
    open_editor_as
    out = "<p><svg><g>ab</g></svg></p>\n<p>k</p>\n"
    rows = { '<script>var s="</p>";</script>' => %(<p>\n<script>var s="</p>";</script>|</p>),
             '<style>a::after{content:"<i>"}</style>' => %(<p>\n<style>a::after{content:"<i>"}</style>|</p>),
             '<textarea><b>x</b></textarea>' => '<p><textarea>&lt;b&gt;x&lt;/b&gt;</textarea>|</p>',
             '<noscript><p>no scripts</p></noscript>' => '<p><noscript><p>no scripts</p></noscript>|</p>' }

    %w[insert paste set].each do |how|
      rows.each do |markup, stored|
        expect(put_at_caret('<svg><g>ab</g></svg>', 'g', "<p>k</p>#{markup}", how)).to eq("#{out}#{stored}")
      end
    end
    expect(put_at_caret('<svg><text>ab</text></svg>', 'text', '<b>k</b><script>var s="<i>";</script>'))
      .to eq('<p><svg><text>a<tspan font-weight="bold">k</tspan>b</text></svg><script>var s="<i>";</script>|</p>')
  end

  # An element of svg before such an element stays at the caret. A style element stays there too when the
  # rules of svg and of HTML give the same text for it.
  it 'keeps an element of svg at the caret when a script element of HTML follows it' do
    open_editor_as

    expect(put_at_caret('<svg><g>ab</g></svg>', 'g', '<p>k</p><circle r="1"/><script>a<b</script>'))
      .to eq(%(<p><svg><g>a<circle r="1"></circle>b</g></svg></p>\n<p>k</p>\n<p>\n<script>a<b</script>|</p>))
    expect(put_at_caret('<svg><g>ab</g></svg>', 'g', '<p>k</p><style>.a{}</style><circle r="1"/>'))
      .to eq(%(<p><svg><g>a<style>.a{}</style><circle r="1"></circle>b</g></svg></p>\n<p>k|</p>))
  end

  # A caret in an element of HTML keeps the rules of HTML, also in an element of MathML that holds HTML.
  it 'reads an insert at a caret in an element of HTML with the rules of HTML' do
    open_editor_as

    expect(put_at_caret('<p>ab</p>', 'p', '<style>x<!--y</style>z')).to eq('<p>a<style>x<!--y</style>z|b</p>')
    expect(put_at_caret('<p><math><mi>ab</mi></math></p>', 'mi', '<style>x<!--y</style>z'))
      .to eq('<p><math><mi>a<style>x<!--y</style>z|b</mi></math></p>')
  end

  # The editor of a role that is not trusted removes an svg element, so it has no such caret.
  it 'keeps the rules of TinyMCE for an insert at a caret of a role that is not trusted' do
    open_editor_as_writer

    expect(put_at_caret('<p>ab</p>', 'p', '<style>x<!--y</style>z')).to eq('<p>az|b</p>')
    expect(put_at_caret('<p>ab</p>', 'p', '<!--open')).to eq('<p>a&lt;!--open|b</p>')
  end

  # TinyMCE puts its marker after the markup of an insert. When that markup ends in a tag with no end,
  # TinyMCE read the marker as attributes of that tag, and a save stored U+200B. A content load stores such a
  # tag as text, so an insert now does the same.
  it 'stores a tag with no end at the end of an insert as text' do
    open_editor_as

    %w[insert paste].each do |how|
      { '<a b="' => '<p>a&lt;a b="|b</p>', '<a b="x" c' => '<p>a&lt;a b="x" c|b</p>',
        '<i>t</i><img src="x" alt="' => '<p>a<i>t</i>&lt;img src="x" alt="|b</p>',
        '<a b="{$caret}' => '<p>a&lt;a b="|b</p>' }.each do |markup, stored|
        expect(put_at_caret('<p>ab</p>', 'p', markup, how)).to eq(stored)
      end
    end
    expect(put_at_caret('<p>ab</p>', 'p', 'x{$caret}y<a b="')).to eq('<p>ax|y&lt;a b="b</p>')
  end

  # TinyMCE ends a tag at a ">" in a value with no second quote. So its tag with no end can start later than
  # that of a browser. TinyMCE also reads a comment with no end as text, and then a tag after it.
  it 'stores the tag that TinyMCE reads with no end at the end of an insert as text' do
    open_editor_as

    { '<a b="x<y' => '<p>a&lt;a b="x&lt;y|b</p>', '<!--x<a b="' => '<p>a&lt;!--x&lt;a b="|b</p>',
      '<a b="x"><i c="' => '<p>a<a b="x">&lt;i c="|</a>b</p>',
      '<textarea><a b="' => '<p>a<textarea>&lt;a b="</textarea>|b</p>' }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # Before, such an insert stopped with an error in the editor of a role that is not trusted.
  it 'stores such a tag as text for a role that is not trusted' do
    open_editor_as_writer

    { '<a b="' => '<p>a&lt;a b="|b</p>', '<a b="x" c' => '<p>a&lt;a b="x" c|b</p>',
      "<a b='" => "<p>a&lt;a b='|b</p>", '<!--x<a b="' => '<p>a&lt;!--x&lt;a b="|b</p>',
      "<a b=\"<template><a b='" => "<p>a<a b=\"&quot;&lt;template\">&lt;a b='|</a>b</p>" }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # TinyMCE reads an open comment as text, and a browser reads a comment. The step for a tag with no end made
  # text of the "<" of such a comment, so the markup in the comment became content.
  it 'keeps an open comment at the start of an insert as a comment, with the markup in it' do
    open_editor_as

    %w[insert paste].each do |how|
      { '<!--<script>window.top.camaRan = 1</script>' => '<p>a<!--<script>window.top.camaRan = 1</script>-->|b</p>',
        '<!-- <b>secret</b>' => '<p>a<!-- <b>secret</b>-->|b</p>' }.each do |markup, stored|
        expect(put_at_caret('<p>ab</p>', 'p', markup, how)).to eq(stored)
      end
    end
    expect(page.evaluate_script('window.camaRan')).to be_nil
  end

  it 'keeps a whole comment and a whole script element before an open comment or a tag with no end' do
    open_editor_as

    { '<!--more--><p>intro</p><?php echo 1' => "<p>a<!--more--></p>\n<p>intro</p>\n<p>&lt;?php echo 1|b</p>",
      '<!-- start --><i>x</i><!-- end' => '<p>a<!-- start --><i>x</i>&lt;!-- end|b</p>',
      '<script>a="<script>";</script><!--' => '<p>a<script>a="<script>";</script>&lt;!--|b</p>',
      '<textarea><textarea></textarea><!--' =>
        '<p>a<textarea>&lt;textarea&gt;</textarea>&lt;!--|b</p>' }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # The step read the first "<" of such an insert as the start of a tag with no end. So the code of the script
  # showed as text.
  it 'shows no code of a script element before an open comment for a role that is not trusted' do
    open_editor_as_writer

    { '<script>a="<script>";</script><!--' => '<p>a&lt;!--|b</p>',
      '<!--more--><p>intro</p><?php echo 1' =>
        "<p>a<!--more--></p>\n<p>intro</p>\n<p>&lt;?php echo 1|b</p>" }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # A "<" that starts no tag also counted as a try, and the step stopped after eight tries.
  it 'stores a tag with no end as text, also after many "<" characters in its value' do
    open_editor_as

    { '<a title="1<2<3<4<5<6<7<8<9' => '<p>a&lt;a title="1&lt;2&lt;3&lt;4&lt;5&lt;6&lt;7&lt;8&lt;9|b</p>',
      "<a b=\"#{'<y' * 9}" => "<p>a&lt;a b=\"#{'&lt;y' * 9}|b</p>" }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # A browser reads a tag where "/" follows the name, and TinyMCE reads text there. The step that reads the
  # tags of an insert follows the browser, so that tag took the marker of TinyMCE.
  describe 'a tag with no end and a "/" after its name' do
    let(:rows) do
      { '<a/b="' => '<p>a&lt;a/b="|b</p>', 'x<img/src="y' => '<p>ax&lt;img/src="y|b</p>',
        '<b>k</b><a/href="' => '<p>a<strong>k</strong>&lt;a/href="|b</p>', '<a/b' => '<p>a&lt;a/b|b</p>' }
    end

    it 'is stored as text at the end of an insert of a trusted role' do
      open_editor_as

      rows.each { |markup, stored| expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored) }
    end

    it 'is stored as text at the end of an insert of a role that is not trusted' do
      open_editor_as_writer

      rows.each { |markup, stored| expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored) }
    end
  end

  # A browser drops an end tag with no end, and ends the element there. As text, that tag left the element
  # open for TinyMCE, which put its marker into the element.
  it 'ends an element whose end tag has no end at the end of an insert' do
    open_editor_as

    %w[insert paste].each do |how|
      { '<textarea>abc</textarea ' => '<p>a<textarea>abc</textarea>|b</p>',
        '<textarea>abc</textarea x="' => '<p>a<textarea>abc</textarea>|b</p>',
        '<title>t</title x' => '<p>a<title>t</title>|b</p>', '<style>a{}</style x' => '<p>a<style>a{}</style>|b</p>',
        '<script>a()</script ' => '<p>a<script>a()</script>|b</p>' }.each do |markup, stored|
        expect(put_at_caret('<p>ab</p>', 'p', markup, how)).to eq(stored)
      end
    end
  end

  # A browser reads an end tag with no ">" at the end of the markup as text. TinyMCE then put its marker into
  # the element, and a save stored U+200B.
  it 'ends an element at its end tag with no ">" at the end of an insert' do
    open_editor_as

    %w[insert paste].each do |how|
      { '<textarea>x</textarea' => '<p>a<textarea>x</textarea>|b</p>',
        '<title>t</title' => '<p>a<title>t</title>|b</p>', '<style>a{}</style' => '<p>a<style>a{}</style>|b</p>',
        '<iframe>i</iframe' => '<p>a<iframe>i</iframe>|b</p>' }.each do |markup, stored|
        expect(put_at_caret('<p>ab</p>', 'p', markup, how)).to eq(stored)
      end
    end
  end

  it 'ends an element at such an end tag for a role that is not trusted' do
    open_editor_as_writer

    { '<textarea>x</textarea' => '<p>a<textarea>x</textarea>|b</p>', '<title>t</title' => '<p>a|b</p>',
      '<iframe>i</iframe' => '<p>a<iframe>i</iframe>|b</p>' }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # Before, such an insert of a script or xmp element stopped with an error for that role.
  it 'ends such an element for a role that is not trusted, and removes one that TinyMCE does not keep' do
    open_editor_as_writer

    { '<textarea>abc</textarea ' => '<p>a<textarea>abc</textarea>|b</p>', '<script>a()</script ' => '<p>a|b</p>',
      '<xmp>x</xmp ' => '<p>a|b</p>', '<iframe>i</iframe ' => '<p>a<iframe>i</iframe>|b</p>' }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # TinyMCE puts its marker into a template element that is open at the end of an insert. The content of a
  # template element is no part of the document, so TinyMCE found no marker there, and a save stored U+200B.
  # Such an insert now gets the end tag of the template element.
  it 'stores no marker of TinyMCE in a template element that is open at the end of an insert' do
    open_editor_as

    %w[insert paste].each do |how|
      { '<template>' => '<p>a<template></template>|b</p>',
        '<template><b>x' => '<p>a<template><strong>x</strong></template>|b</p>',
        '<template><template>y' => '<p>a<template><template>y</template></template>|b</p>',
        '<b><template>x' => '<p>a<strong><template>x</template>|</strong>b</p>',
        '<template>x<!--' => '<p>a<template>x&lt;!--</template>|b</p>',
        '<template>x</' => '<p>a<template>x&lt;/</template>|b</p>',
        '<template><b>x<!--c' =>
          '<p>a<template><strong>x&lt;!--c</strong></template>|b</p>' }.each do |markup, stored|
        expect(put_at_caret('<p>ab</p>', 'p', markup, how)).to eq(stored)
      end
    end
    expect(put_at_caret('<p>ab</p>', 'p', '<template>x</template>')).to eq('<p>a<template>x</template>|b</p>')
  end

  # After a col start tag, a template element ignores most start tags, but it keeps a comment. The inert document
  # reads the content of a noscript element as markup, so that element stays aside during the read.
  it 'ends an open template element after a col start tag, with a noscript element, and in nine such elements' do
    open_editor_as
    nine = "<p>a#{'<template>' * 9}x#{'</template>' * 9}|b</p>"

    { '<template><col>' => '<p>a<template></template>|b</p>',
      '<template><col><template>z' => '<p>a<template><template>z</template></template>|b</p>',
      '<template><noscript><!--</noscript>' => '<p>a<template><noscript><!--</noscript></template>|b</p>',
      "#{'<template>' * 9}x" => nine }.each do |markup, stored|
      expect(put_at_caret('<p>ab</p>', 'p', markup)).to eq(stored)
    end
  end

  # TinyMCE puts no marker into a part of a table. With the end tag of the template element there, it stored
  # U+200B. A caption element holds the marker.
  it 'keeps an insert whose open template element is in a part of a table as it is' do
    open_editor_as

    in_table = put_at_caret('<p>ab</p>', 'p', '<table><template>x')
    in_caption = put_at_caret('<p>ab</p>', 'p', '<table><caption><template>x')

    expect(in_table.delete("\n")).to eq('<p>a</p><p>x|</p><p>b</p>')
    expect(in_caption.delete("\n"))
      .to eq('<p>a</p><table><caption><template>x</template>|</caption></table><p>b</p>')
  end

  # At a caret in a table cell, TinyMCE drops a table part tag of the insert. Its marker then went into the
  # content of the template element, where TinyMCE does not find it, and a save stored U+200B.
  it 'stores no marker of TinyMCE for a table part with an open template element at a caret in a table cell' do
    open_editor_as
    stored = '<table><tbody><tr><td>a<div><template>x</template>|</div>b</td></tr></tbody></table>'

    %w[<tr> <tbody> <colgroup>].each do |part|
      in_cell = put_at_caret('<table><tbody><tr><td>ab</td></tr></tbody></table>', 'td', "#{part}<template>x")

      expect(in_cell.delete("\n")).to eq(stored)
    end
  end

  # A template element that ignores a script start tag also ignores a script end tag. So such an insert gets
  # the template end tag, and TinyMCE puts its marker after the insert. The next insert goes to that place.
  it 'keeps the caret after an insert that ends in a script element that a template element ignores' do
    open_editor_as_writer

    insert_markup('<svg></svg><template><col><script>x')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>wX</p>')
  end

  # A template element in the text of the ignored script is an element for a browser, and so is a script
  # element in it. So such an insert gets the script end tag first, and then the end tag of each template
  # element.
  it 'ends a script element in a template element in the text of an ignored script at an insert' do
    open_editor_as

    insert_markup('<template><col><script>a</script><template><script>x')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>w<template><template><script>x</script></template></template>X</p>')
  end

  # In an open comment or tag, a browser reads an added end tag as text. So an insert that ends in one, in
  # the text of an ignored script, gets no end tag. TinyMCE puts its marker before the insert, and the next
  # insert goes to that place.
  it 'adds no end tag to an insert that ends in an open comment or tag in the text of an ignored script' do
    open_editor_as_writer

    ['<template><col><script>x<!--y', '<template><col><script>x<a b="'].each do |markup|
      insert_markup(markup)
      page.execute_script("tinymce.get('post_content').insertContent('X')")
      expect(content).to eq('<p>wX</p>')
    end
  end

  # The editor of a trusted role stores no end tag in such a comment. The comment gets its end from TinyMCE.
  it 'stores no end tag in an open comment in the text of an ignored script for a trusted role' do
    open_editor_as

    insert_markup('<template><col><script>x<!--y')
    expect(content).to eq('<p>w<template><!--y--></template></p>')
  end

  # A template element after a col start tag ignores a noscript start tag too, and the text after it. So the
  # editor of a trusted role stores no part of an ignored script or noscript element, and no marker of TinyMCE.
  # The next insert goes to the place after the template element.
  it 'drops a noscript element in the text of an ignored script at an insert of a trusted role' do
    open_editor_as

    insert_markup('<template><col><script></script><noscript>x')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>w<template></template>X</p>')
  end

  # The editor of a trusted role also drops those elements from content that it loads. A script can stand
  # before the noscript start tag there. The paragraph after the template element stays, also at a second save.
  # A noscript element before the template element stays too.
  it 'drops a noscript element that a template element ignores in content of a trusted role' do
    open_editor_as
    empty = "<p><template></template></p>\n<p>c</p>"

    { '<template><col><script>a</script><noscript>y</template><p>c</p>' => empty,
      '<p>a</p><template><col><noscript>x</template><p>c</p>' => "<p>a</p>\n#{empty}",
      '<noscript>n</noscript><template><col><noscript><b>x</template><p>c</p>' =>
        "<noscript>n</noscript>\n#{empty}" }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # TinyMCE can put no marker in raw text, such as the text of a textarea element. So the caret text leaves
  # an insert there, the element gets its end tag, and the editor stores no marker of TinyMCE.
  it 'stores no marker of TinyMCE for an insert with the caret text in an element with raw text' do
    open_editor_as

    { '<p>a<p>b</p><svg><foreignObject><textarea>{$caret}' =>
        "<p>w</p>\n<p>a</p>\n<p>b</p>\n<p><svg><foreignobject><textarea></textarea></foreignobject></svg></p>",
      '<h3>T</h4><noscript>x{$caret}' => "<p>w</p>\n<h3>T</h3>\n<p><noscript>x</noscript></p>",
      '<p>a<p>b</p><textarea>{$caret}' => "<p>w</p>\n<p>a</p>\n<p>b</p>" }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq(stored)
    end
  end

  # The marker of TinyMCE is a span element, and a span start tag ends an svg or math element for a browser.
  # So the caret text also leaves such an element when the content after it gets an end. In an element that
  # holds HTML, such as foreignObject, the caret text stays.
  it 'takes the caret text out of an svg or math element whose content gets an end' do
    open_editor_as

    { '<svg>{$caret}<![CDATA[a>b' => '<svg><![CDATA[a>b]]></svg>X',
      '<math><mrow>{$caret}</mrow><![CDATA[1>0' => '<math><mrow></mrow><![CDATA[1>0]]></math>X',
      '<svg>{$caret}<script><foreignObject><p>y' =>
        '<svg><script><foreignObject><p>y</p></foreignObject></script></svg>X',
      '<svg><foreignObject><p>q{$caret}</p></foreignObject><!--x' =>
        '<svg><foreignobject><p>qX</p></foreignobject><!--x--></svg>' }.each do |markup, stored|
      insert_markup(markup)
      page.execute_script("tinymce.get('post_content').insertContent('X')")
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  # TinyMCE reads the content of a textarea element as text, also in an svg element. So it reads no script
  # start tag there. An end tag that the content gets there is text, so the content gets none.
  it 'adds no end tag to a script element of svg in text that TinyMCE reads as raw text' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><svg><textarea><script><g>x'))
      .to eq("<p>a</p>\n<p><textarea>&lt;script&gt;&lt;g&gt;x</textarea></p>")
  end

  # With the caret text before it, an insert can end in an element with raw text and no end tag. The insert
  # still gets that end tag, and it raises no error.
  it 'adds the end tag of an element with raw text to an insert with the caret text before it' do
    open_editor_as

    insert_markup('{$caret}<math><textarea><a title="')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>wX<math><textarea></textarea></math></p>')
  end

  # Chrome ends a form element around a second one at the end tag of the second one. So the insert gets one
  # form end tag for the two elements, and its other ends. TinyMCE puts its marker after the insert.
  it 'ends two form elements with one form end tag at an insert in a script element of svg' do
    open_editor_as

    insert_markup('<svg><script><foreignObject><form><object></form></object><form>x')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    stored = '<form><object></object><form>x</form></form>'
    expect(content).to eq("<p>w<svg><script><foreignObject>#{stored}</foreignObject></script></svg>X</p>")
  end

  # An insert can end in a tag with no end after an svg element. That tag stays in the insert, and the marker
  # of TinyMCE at the end of the insert goes into it. So the caret text then stays in the raw text, and the
  # editor stores no marker.
  it 'stores no marker of TinyMCE for an insert with the caret text in raw text and a tag with no end' do
    open_editor_as

    insert_markup('<svg><g><style>x{$caret}</svg><g')
    expect(content).to eq('<p>w<svg><g><style>x</style></g></svg></p>')
  end

  # An element with raw text can end before a tag with no end. TinyMCE then puts its marker after the insert.
  # So the caret text leaves that raw text. A browser drops that tag, so it leaves the insert too. Before,
  # the tag took the marker, and the editor stored U+200B or the text of the tag.
  it 'stores no marker of TinyMCE for an insert with the caret text in raw text that ends before a tag' do
    open_editor_as

    { '<svg></svg><textarea>a{$caret}b</textarea><a b="' => '<p>w<svg></svg><textarea>ab</textarea></p>',
      '<svg><style>.a{}{$caret}.b{}</style><rect></rect></svg><b c="' =>
        '<p>w<svg><style>.a{}.b{}</style><rect></rect></svg></p>',
      '<svg><style>x{$caret}</style></svg>y<g' => '<p>w<svg><style>x</style></svg>y</p>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq(stored)
    end
  end

  # TinyMCE reads the text {$caret} only in an insert. A script can also set content at the selection, and
  # that text is content there. Before, the editor removed it from the text of a textarea element.
  it 'keeps the text {$caret} in content that a script sets at the selection' do
    open_editor_as

    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<p>w</p>');
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      editor.selection.setContent('<textarea>var a = "{$caret}";</textarea>');
    JS
    expect(content).to eq('<p>w<textarea>var a = "{$caret}";</textarea></p>')
  end

  # In the text of a script that a template element ignored, the caret text leaves the insert too. No end
  # tag ends that script in the open value, so TinyMCE puts its marker before the insert.
  it 'puts the caret before an insert with the caret text and an open value in the text of an ignored script' do
    open_editor_as

    insert_markup('<template><col><script>x{$caret}<a b="')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>wX<template></template></p>')
  end

  # A browser can keep a b element in its list of formatting elements that is not open. The first b end tag
  # then ends no element. So the search reads the content again, and the insert gets the ends that are left.
  it 'ends a formatting element in a script element of svg whose first end tag ends no element' do
    open_editor_as

    insert_markup('<svg><script><foreignObject><b><div><b></div>')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content)
      .to eq('<p>w<svg><script><foreignObject><b><div><b></b></div></b></foreignObject></script></svg>X</p>')
  end

  # The caret text can stand in the tag with the open value. A browser drops that tag with the caret text.
  # So the caret text leaves the insert, and the editor stores no marker.
  it 'stores no marker of TinyMCE for an insert with the caret text in a tag with an open value' do
    open_editor_as

    insert_markup('<svg><style><a title=">{$caret}')
    expect(content).to eq('<p>w<svg><style></style></svg></p>')
  end

  # With the caret text in the insert, TinyMCE adds no marker to its end. So the insert gets the end tag of
  # an element with raw text only where a browser reads that tag. In the textarea element here, a browser
  # reads a style end tag as text.
  it 'adds no end tag that a browser reads as text to an insert with the caret text' do
    open_editor_as

    insert_markup('{$caret}<svg><style><p><textarea>')
    expect(content).to eq("<p>w<svg><style></style></svg></p>\n<p><textarea></textarea></p>")
  end

  # A tag with an open value at the end of an insert leaves the insert, also when TinyMCE reads a p end tag
  # after it. The insert then raises no error in the editor of a role that is not trusted.
  it 'raises no error for an insert that ends in a tag with an open value and a p end tag in an svg script' do
    open_editor_as_writer

    insert_markup('<svg><script><a title="<p></p>')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>wX</p>')
  end

  # Four b elements with different attributes stay in the list of a browser, and none of them is open. Each
  # round of the search ends one of them, and the last round ends the open b element.
  it 'ends an open formatting element after four elements of that name that are not open' do
    open_editor_as
    inner = '<b a="1"><b a="2"><b a="3"><b a="4">'

    insert_markup("<svg><script><foreignObject><b><div>#{inner}</div>")
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    stored = "<b><div>#{inner}</b></b></b></b></div></b>"
    expect(content).to eq("<p>w<svg><script><foreignObject>#{stored}</foreignObject></script></svg>X</p>")
  end

  # The content of a role that is not trusted gets no end tag in text that TinyMCE reads as raw text. The
  # search for an element with raw text then ends the textarea element, and the caret stays after the insert.
  it 'keeps the caret after an insert of a script of svg in text that TinyMCE reads as raw text' do
    open_editor_as_writer

    insert_markup('<svg><textarea><script><g>x')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>w<textarea>&lt;script&gt;&lt;g&gt;x</textarea>X</p>')
  end

  # A form end tag in a select element ends no form element, and a browser then ignores each form end tag.
  # So no end tag ends the form element here, or the script element around it. The content gets only the
  # end tag of the select element, and TinyMCE puts its marker before the insert. The editor keeps the form
  # and the select element.
  it 'adds no end tag to a script element of svg with a form element that no end tag ends' do
    open_editor_as
    insert_markup('<svg><script><foreignObject><form><select></form>')
    page.execute_script("tinymce.get('post_content').insertContent('X')")

    expect(content)
      .to eq('<p>wX<svg><script><foreignObject><form><select></select></form></foreignObject></script></svg></p>')
  end

  # An element in such a form element gets its end tag, and so does an open comment. A browser reads those
  # ends, and ignores the form end tag after them.
  it 'ends a template element and a comment in a form element that no end tag ends' do
    open_editor_as

    { '<form><object></form></object><template><p>q' =>
        '<form><object></object><template><p>q</p></template></form>',
      '<form><select></form><!--x' => '<form><select><!--x--></select></form>' }.each do |markup, stored|
      insert_markup("<svg><script><foreignObject>#{markup}")
      page.execute_script("tinymce.get('post_content').insertContent('X')")
      expect(content).to eq("<p>wX<svg><script><foreignObject>#{stored}</foreignObject></script></svg></p>")
    end
  end

  # An insert with a form element that no end tag ends raises no error in the editor of a role that is not
  # trusted. A template element in that form element does not change this. That editor removes the script.
  it 'raises no error for an insert with such a form element in the editor of a role that is not trusted' do
    open_editor_as_writer

    ['<form><table></form></table><p>q', '<form><table></form></table><template>x'].each do |markup|
      insert_markup("<svg><script><foreignObject>#{markup}")
      page.execute_script("tinymce.get('post_content').insertContent('X')")
      expect(content).to eq('<p>wX</p>')
    end
  end

  # TinyMCE reads the content of a style element as text up to its end tag. A browser reads the CDATA
  # section up to the end of the insert.
  it 'ends an open CDATA section after the end tag of a style element in an svg element at an insert' do
    open_editor_as

    insert_markup('<svg><style><![CDATA[x</style></svg>')
    expect(content).to eq('<p>w<svg><style>x&lt;/style&gt;&lt;/svg&gt;</style></svg></p>')
  end

  # A browser reads the CDATA section as text, and the editor writes that text without the marks of the section.
  it 'ends an open CDATA section of a script element in an svg element at an insert' do
    open_editor_as

    { '<svg><script><![CDATA[x' => '<svg><script>x</script></svg>',
      '<svg><script><![CDATA[a<!--b]]>' => '<svg><script>a&lt;!--b</script></svg>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  # A browser ends a comment at "--!>" too, and reads "<!--" in a tag as a part of that tag.
  it 'adds no end to a comment that has its end, or to a tag, at an insert in an svg element' do
    open_editor_as

    { '<svg><script><!-- a --!> b' => '<svg><script><!-- a --> b</script></svg>',
      '<svg><script><a title="<!--">x' => '<svg><script><a title="&lt;!--">x</a></script></svg>',
      '<math><script><!-->' => '<math><script><!----></script></math>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  # TinyMCE reads the content of a style and a title element as text, also in an svg element.
  it 'ends an open comment of a style or a title element in an svg element at an insert' do
    open_editor_as

    { '<svg><style><!--x' => '<svg><style><!--x--></style></svg>',
      '<svg><title><!--x' => '<svg><title><!--x--></title></svg>' }.each do |markup, stored|
      insert_markup(markup)
      expect(content).to eq("<p>w#{stored}</p>")
    end
  end

  # TinyMCE reads the content of some elements as text, up to the first end tag with the name of the element.
  # In an svg or math element, a browser reads that content as markup, and "<!y</title>" is a comment there.
  # The editor stored a comment start with no end, which hid the content after it on a page. The editor now
  # ends such an element where a browser ends it. The comment comes back as the editor document writes it.
  it 'ends each element with raw text of an svg element where a browser ends it' do
    open_editor_as

    %w[title style textarea noscript xmp noembed noframes iframe video audio object].each do |name|
      stored = "<p>a</p>\n<p><svg><#{name}>x<!--y</#{name}--></#{name}></svg></p>\n<p>c</p>"

      expect(through_the_editor("<p>a</p><svg><#{name}>x<!y</#{name}></svg><p>c</p>")).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  it 'ends an element with raw text of a math element where a browser ends it' do
    open_editor_as
    stored = "<p><math><mtext><style>a</style></mtext><style>b<!--c</style--></style></math></p>\n<p>c</p>"

    expect(through_the_editor('<math><mtext><style>a</style></mtext><style>b<!c</style></math><p>c</p>')).to eq(stored)
    expect(through_the_editor(stored)).to eq(stored)
  end

  # The end tag in the comment ends no element, also when the comment has its end.
  it 'reads an end tag in a comment of such an element as a part of the comment' do
    open_editor_as

    ['<svg><style><!--</style>--></style></svg>',
     '<svg><textarea>x<!--y</textarea--></textarea><noscript>n<!--</noscript>--></noscript></svg>'].each do |markup|
      stored = "<p>a</p>\n<p>#{markup}</p>\n<p>c</p>"

      expect(through_the_editor("<p>a</p>#{markup}<p>c</p>")).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # A browser reads the comment up to the end of the content. The editor ends the comment and the style
  # element there. Before, each save added a paragraph with "-->".
  it 'ends an open comment that holds the end tag of a style element of an svg element' do
    open_editor_as
    stored = "<p>a</p>\n<p><svg><style>x<!-- y</style>z--></style></svg></p>"

    expect(through_the_editor('<p>a</p><svg><style>x<!-- y</style>z')).to eq(stored)
    expect(through_the_editor(stored)).to eq(stored)
  end

  # A p start tag ends an svg element for a browser, and each element in it. An end tag of an element around
  # the element ends it too.
  it 'ends such an element at a tag that ends it for a browser' do
    open_editor_as

    { '<svg><textarea><p>x</p></textarea></svg>' => "<p><svg><textarea></textarea></svg></p>\n<p>x</p>",
      '<svg><g><style>x</g>y</style></svg><p>c</p>' =>
        "<p><svg><g><style>x</style></g>y</svg></p>\n<p>c</p>" }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # The text after a plaintext start tag in a noscript element of svg goes into a pre element. An end tag in
  # a comment before that start tag ends no element.
  it 'reads no end tag in a comment before a plaintext start tag in a noscript element of an svg element' do
    open_editor_as
    markup = '<svg><noscript>x<!--y</noscript--><foreignObject><pre>z&lt;b&gt;k</pre></foreignObject></noscript></svg>'
    stored = "<p>a</p>\n<p>#{markup}</p>"

    expect(through_the_editor('<p>a</p><svg><noscript>x<!y</noscript><foreignObject><plaintext>z<b>k')).to eq(stored)
    expect(through_the_editor(stored)).to eq(stored)
  end

  # TinyMCE serializes a copy of its document that runs no script. That copy writes the text of a noscript
  # element of HTML with character references. The editor writes them as their characters again, as TinyMCE
  # does for a noscript element that it parses. Without that step, the text grew at each save.
  it 'keeps the text of a noscript element of HTML in an element with raw text of an svg element' do
    open_editor_as

    ['<svg><title><noscript>&amp; &lt;b&gt;</noscript></title></svg>',
     '<svg><style><foreignObject><noscript><b>x</noscript></foreignObject></style></svg>'].each do |markup|
      expect(through_the_editor(markup)).to eq("<p>#{markup}</p>")
      expect(through_the_editor("<p>#{markup}</p>")).to eq("<p>#{markup}</p>")
    end
  end

  # TinyMCE reads the content of a script element of svg as text too. The media plugin of TinyMCE gives a
  # video element the same rule, after the setup of Camaleon. Before, the text of a noscript element in such
  # an element grew at each save.
  it 'keeps the text of a noscript element of HTML in a script or video element of an svg or math element' do
    open_editor_as

    ['<svg><video><foreignObject><noscript>a&lt;b</noscript></foreignObject></video></svg>',
     '<svg><script><foreignObject><noscript>a&lt;b</noscript></foreignObject></script></svg>',
     '<math><script><mtext><noscript>a&lt;b</noscript></mtext></script></math>'].each do |markup|
      expect(through_the_editor(markup)).to eq("<p>#{markup}</p>")
      expect(through_the_editor("<p>#{markup}</p>")).to eq("<p>#{markup}</p>")
    end
  end

  # TinyMCE reads the content of a noscript element as text, and at a save it writes each character reference
  # in that text as its character. In an svg or math element, a browser reads markup in a noscript element.
  # Before, a save made an img element of "&lt;img&gt;" in a comment, in a text or in a value there.
  it 'keeps the text of a noscript element of an svg or math element as written at a save' do
    open_editor_as
    in_html = '<style>a&lt;b{}</style><noscript>a<b &amp;lt;</noscript>'
    in_template = '<template>&lt;b&gt;<!--&gt;--><i title="&lt;">k</i></template>'

    ['<svg><noscript><!--</noscript> --&gt;&lt;img src=x onerror=a()&gt; --></noscript></svg>',
     '<svg><noscript>&lt;img src=x onerror=a()&gt; &amp;amp; a&nbsp;b</noscript></svg>',
     '<svg><noscript><a title="&quot;&gt;&lt;img src=x onerror=a()&gt;">t</a></noscript></svg>',
     '<math><noscript><mi>&lt;b&gt;</mi><!--&amp;--></noscript></math>',
     "<svg><noscript><foreignObject>#{in_html}</foreignObject></noscript></svg>",
     "<svg><noscript><foreignObject>#{in_template}</foreignObject></noscript></svg>"].each do |markup|
      expect(through_the_editor(markup)).to eq("<p>#{markup}</p>")
      expect(through_the_editor("<p>#{markup}</p>")).to eq("<p>#{markup}</p>")
    end
  end

  # TinyMCE reads the content of an element such as style as text, also in an svg element, and writes that
  # text as it is. Before, the text of a noscript element of svg in such an element grew at each save.
  it 'keeps the text of a noscript element of svg in an element with raw text as written at a save' do
    open_editor_as

    ['<svg><style><noscript>&lt;b&gt;</noscript></style></svg>',
     '<svg><textarea><noscript>x &lt; y</noscript></textarea></svg>',
     '<svg><iframe><noscript>&lt;i&gt;</noscript></iframe></svg>',
     '<math><style><noscript><!-- a&b --></noscript></style></math>'].each do |markup|
      expect(through_the_editor(markup)).to eq("<p>#{markup}</p>")
      expect(through_the_editor("<p>#{markup}</p>")).to eq("<p>#{markup}</p>")
    end
  end

  # A read with the no_events option gets no copy of TinyMCE, so the editor gives the serializer its own copy.
  # That copy writes the text of a noscript element of HTML with character references too (above).
  it 'keeps the text of a noscript element of an svg element at a read with the no_events option' do
    open_editor_as
    title = '<title><foreignobject><noscript>&lt;/noscript&gt;&lt;b&gt;x</noscript></foreignobject></title>'
    markup = "<svg><noscript>&lt;img src=x onerror=a()&gt;</noscript>#{title}</svg>"

    stored = page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return editor.getContent({ no_events: true });
      })(arguments[0])
    JS
    expect(stored).to eq("<p>#{markup}</p>")
  end

  # TinyMCE serializes that copy only for a read with events. A read with the no_events option gets the text
  # of the document, which has no added character reference. Before, the editor wrote the characters of that
  # text too, and "&lt;/noscript&gt;" became an end tag.
  it 'keeps the text of such a noscript element at a read with the no_events option' do
    open_editor_as
    text = '<noscript>&lt;/noscript&gt;&lt;b&gt;x</noscript>'

    stored = page.evaluate_script(<<~JS, "<svg><title><foreignObject>#{text}</foreignObject></title></svg>")
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return editor.getContent({ no_events: true });
      })(arguments[0])
    JS
    expect(stored).to eq("<p><svg><title><foreignobject>#{text}</foreignobject></title></svg></p>")
  end

  # In an element that holds HTML, such as desc, a textarea element is an element of HTML. A browser reads
  # its content as text, up to its end tag. Outside an svg element, the rule of TinyMCE stays too.
  it 'keeps the rule of TinyMCE for an element of HTML with raw text' do
    open_editor_as

    { '<svg><desc><textarea>x<!y</textarea></desc></svg>' =>
        '<p><svg><desc><textarea>x&lt;!y</textarea></desc></svg></p>',
      '<svg><foreignObject><title>h<!y</title></foreignObject></svg>' =>
        '<p><svg><foreignobject><title>h&lt;!y</title></foreignobject></svg></p>',
      '<p>a</p><style>x<!y</style><p>c</p>' => "<p>a</p>\n<style>x<!y</style>\n<p>c</p>" }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
    end
  end

  # The editor of a role that is not trusted removes an svg element, and a style or title element with its
  # text. Before, TinyMCE ended such an element at the end tag in the comment or in the value. The text
  # after that tag stayed in the content.
  it 'leaves no part of the text of such an element in the content of a role that is not trusted' do
    open_editor_as_writer

    ['<svg><style><!--</style>--></style></svg><p>c</p>', '<svg><title>x<a b="</title>">y</a></title></svg><p>c</p>',
     '<svg><style><![CDATA[</style>]]></style></svg><p>c</p>'].each do |markup|
      expect(through_the_editor(markup)).to eq('<p>c</p>')
    end
  end

  # For a role that is not trusted, TinyMCE removes the svg element and keeps a video element as an element
  # of HTML. The next load ends that element at its first end tag, so the first save ends it there too.
  # Before, the first save put the paragraph into the element, and the second save moved it out.
  it 'ends an element of svg that TinyMCE keeps at its first end tag for a role that is not trusted' do
    open_editor_as_writer

    { '<svg><video><!--x</video></svg><p>c</p>' => "<p><video width=\"300\" height=\"150\"><!--x</video></p>\n<p>c</p>",
      '<svg><textarea><!--x</textarea></svg><p>c</p>' => "<p><textarea>&lt;!--x</textarea></p>\n<p>c</p>",
      '<math><iframe><![CDATA[x</iframe></math><p>c</p>' => "<p><iframe><![CDATA[x</iframe></p>\n<p>c</p>",
      '<svg><noscript></audio></svg>' => '<noscript></audio></svg></noscript>' }.each do |markup, stored|
      expect(through_the_editor(markup)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # TinyMCE can parse an insert two times. For a role that is not trusted, the second parse has no svg element
  # around a title element. It ended that element at its first end tag. An audio element after that tag then took the
  # content after the caret. So such an insert loses the title element first, up to where a browser ends it.
  it 'keeps the content after the caret out of an insert with a title element of svg for a role that is not trusted' do
    open_editor_as_writer

    { '<svg> <title><?x</title><audio>' => '<p>A B</p>', '<svg><title>x<!--y</title>z' => '<p>AB</p>',
      '<svg><title>x</title><audio>' => '<p>A<audio></audio>B</p>' }.each do |markup, stored|
      page.execute_script(<<~JS, markup)
        var editor = tinymce.get('post_content');
        editor.setContent('<p>AB</p>');
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
        editor.insertContent(arguments[0]);
      JS
      expect(content).to eq(stored)
    end
  end

  # A browser reads a comment in each element of an svg or math element, also in an element of HTML there.
  # TinyMCE reads the content of a title element as text, so the b element gets its end tag too.
  it 'ends an open comment in an element of HTML in an svg or math element for a trusted role' do
    open_editor_as

    { '<svg><title><b><!--x' => '<svg><title><b><!--x--></b></title></svg>',
      '<svg><foreignObject><b><!--x' => '<svg><foreignobject><strong><!--x--></strong></foreignobject></svg>',
      '<math><mtext><i><!--x-' => '<math><mtext><i><!--x--></i></mtext></math>' }.each do |markup, stored|
      first = through_the_editor("<p>a</p>#{markup}")

      expect(first).to eq("<p>a</p>\n<p>#{stored}</p>")
      expect(through_the_editor(first)).to eq(first)
    end
  end

  it 'raises no error for an insert that ends in an open comment in a title element of an svg element' do
    open_editor_as

    insert_markup('<svg><title><b><!--x')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>w<svg><title><b><!--x--></b></title></svg>X</p>')
  end

  # A browser drops a tag that the content ends in, and "<?" with no ">" after it. It reads "</" at the end
  # as text. The content of a trusted role stays the same at a second save.
  it 'drops a tag with no end at the end of content in an svg or math element for a trusted role' do
    open_editor_as

    { '<svg><g><a b="' => '<svg><g></g></svg>',
      '<svg><foreignObject><p>q<a b="' => '<svg><foreignobject><p>q</p></foreignobject></svg>',
      '<svg><title><g><a b="' => '<svg><title><g></g></title></svg>',
      '<svg><style>x<?' => '<svg><style>x</style></svg>',
      '<math><mi><b>t<i ' => '<math><mi><strong>t</strong></mi></math>',
      '<svg><title></' => '<svg><title>&lt;/</title></svg>' }.each do |markup, stored|
      first = through_the_editor("<p>a</p>#{markup}")

      expect(first).to eq("<p>a</p>\n<p>#{stored}</p>")
      expect(through_the_editor(first)).to eq(first)
    end
  end

  it 'stores no marker of TinyMCE for an insert that ends in a tag with no end in a title element of svg' do
    open_editor_as

    insert_markup('<svg><title><g><a b="')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content).to eq('<p>w<svg><title><g></g></title></svg>X</p>')
  end

  # Outside an svg or math element, the editor of a trusted role keeps such a tag and such a comment as text.
  it 'keeps a tag with no end and an open comment as text outside an svg or math element' do
    open_editor_as

    expect(through_the_editor('<p>a</p><p>q<a b="')).to eq("<p>a</p>\n<p>q&lt;a b=\"</p>")
    expect(through_the_editor('<p>a</p><p><b><!--x')).to eq("<p>a</p>\n<p><strong>&lt;!--x</strong></p>")
  end

  # The editor of a role that is not trusted keeps the rules of TinyMCE for such content.
  it 'keeps a tag with no end in an svg element as text for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><svg><g><a b="')).to eq("<p>a</p>\n<p>&lt;a b=\"</p>")
  end

  # A save keeps the text of a noscript element of svg as written. So "</" stays there as text, as in each
  # other element of svg. Before, that text left the content: TinyMCE wrote "&lt;/" as "</" at a save.
  it 'stores the text "</" at the end of content in a noscript element of an svg element as text' do
    open_editor_as
    first = through_the_editor('<p>a</p><svg><noscript>x</')

    expect(first).to eq("<p>a</p>\n<p><svg><noscript>x&lt;/</noscript></svg></p>")
    expect(through_the_editor(first)).to eq(first)
  end

  # TinyMCE reads the content of a title element as text, also in an svg element. It wrote an empty p
  # element into a b element that was open there. The b element now gets its end tag first.
  it 'ends an element that is open in a title element of an svg element for a trusted role' do
    open_editor_as

    expect(through_the_editor('<p>a</p><svg><title><b>t'))
      .to eq("<p>a</p>\n<p><svg><title><b>t</b></title></svg></p>")
  end

  # Starts a second editor whose "special" setting names no script element. With no entry for script in that
  # setting, TinyMCE read the text of a script as markup.
  def start_editor_with_no_script_in_special
    page.execute_script(<<~JS)
      $('body').append('<textarea id="no_script"></textarea>');
      tinymce.init(cama_get_tinymce_settings({ selector: '#no_script', special: 'style' }));
    JS
    wait_for_editor('no_script')
  end

  it 'keeps the text of a script as written when the special setting leaves script out' do
    open_editor_as
    start_editor_with_no_script_in_special

    markup = "<p>a</p>\n<script>if (a<b && c>d) { f(\"<i>y</i>\"); }</script>\n<p>c</p>"
    expect(through_the_editor(markup, editor: 'no_script')).to eq(markup)
  end

  it 'removes the whole script for a role that is not trusted when the special setting leaves script out' do
    open_editor_as_writer
    start_editor_with_no_script_in_special

    markup = '<p>a</p><script>if (a<b && c>d) { f("<i>y</i>"); }</script><p>c</p>'
    expect(through_the_editor(markup, editor: 'no_script')).to eq("<p>a</p>\n<p>c</p>")
  end

  # The settings of a page can permit an svg element for a role that is not trusted. TinyMCE then keeps the
  # title element of that svg element. Before, an insert removed that element, and a content load kept it.
  it 'keeps the title element of an svg element at an insert when the settings of the page permit svg' do
    open_editor_as_writer
    page.execute_script(<<~JS)
      $('body').append('<textarea id="with_svg"></textarea>');
      tinymce.init(cama_get_tinymce_settings({
        selector: '#with_svg',
        extended_valid_elements: 'i[*],div[*],p[*],li[*],a[*],ol[*],ul[*],span[*],svg[*],title,path[*]',
        valid_children: '+body[svg],+p[svg],svg[title|path|#text],title[#text]'
      }));
    JS
    wait_for_editor('with_svg')
    markup = '<svg viewBox="0 0 1 1"><title>Download</title><path d="M0"></path></svg>'

    inserted, pasted = page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var editor = tinymce.get('with_svg'), stored = [];
        [markup, { content: markup, paste: true }].forEach(function (value) {
          editor.setContent('<p>ab</p>');
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector('p').firstChild, 1);
          editor.execCommand('mceInsertContent', false, value);
          stored.push(editor.getContent().replace(/\\n/g, ''));
        });
        return stored;
      })(arguments[0])
    JS
    loaded = through_the_editor("<p>a#{markup}b</p>", editor: 'with_svg').delete("\n")

    expect(loaded).to eq('<p>a<svg viewbox="0 0 1 1"><title>Download</title><path d="M0"></path></svg>b</p>')
    expect([inserted, pasted]).to eq([loaded, loaded])
  end

  # camaleon_editor gives the schema an object of its own for the end of a script element. The object of this
  # example ends the element only at "</script>END".
  it 'reads content with the object of a plugin, and the list of the paste filter with the object of Camaleon' do
    open_editor_as_writer
    page.execute_script(<<~JS)
      window.ofPlugin = {
        lastIndex: 0,
        exec: function (markup) {
          var end = /<\\/script>END/g;
          end.lastIndex = this.lastIndex;
          return end.exec(markup);
        }
      };
      tinymce.on('AddEditor', function (e) {
        e.editor.on('PreInit', function () { e.editor.schema.getSpecialElements().script = window.ofPlugin; });
      });
      $('body').append('<textarea id="of_plugin"></textarea>');
      tinymce.init(cama_get_tinymce_settings({ selector: '#of_plugin' }));
    JS
    wait_for_editor('of_plugin')

    markup = '<p>a</p><script>x</script><p>b</p><script>y</script>END<p>c</p>'
    expect(through_the_editor(markup, editor: 'of_plugin')).to eq("<p>a</p>\n<p>c</p>")

    items = paste('<p>a</p><script>x</script><p>b</p>', choice: 'remove', editor: 'of_plugin')
    expect(items).to eq(['<script>x</script>'])
    expect(content('of_plugin')).to eq("<p>written</p>\n<p>a</p>\n<p>b</p>")
  end

  # The media plugin of TinyMCE sets a RegExp for a video element in its own PreInit listener. That RegExp
  # ends the element at "</videox>". Camaleon keeps it outside an svg element. In an svg element, the
  # element ends where a browser ends it.
  it 'keeps the RegExp of a plugin for an element with raw text outside an svg element' do
    open_editor_as

    ends = page.evaluate_script(<<~JS)
      (function () {
        var rule = tinymce.get('post_content').schema.getSpecialElements().video;
        var endAt = function (markup, from) {
          rule.lastIndex = from;
          var end = rule.exec(markup);
          return end && [end.index, end[0]];
        };
        return [rule instanceof RegExp, endAt('<video>x</videox>y</video>', 7), endAt('<svg><video>x</videox>y</video></svg>', 12)];
      })()
    JS
    expect(ends).to eq([false, [8, '</videox>'], [23, '</video>']])
  end

  # The object of this example ends a style element only at "</style>END".
  it 'reads content with the object that a plugin sets for another element with raw text' do
    open_editor_as_writer
    page.execute_script(<<~JS)
      window.ofPlugin = {
        lastIndex: 0,
        exec: function (markup) {
          var end = /<\\/style>END/g;
          end.lastIndex = this.lastIndex;
          return end.exec(markup);
        }
      };
      tinymce.on('AddEditor', function (e) {
        e.editor.on('PreInit', function () { e.editor.schema.getSpecialElements().style = window.ofPlugin; });
      });
      $('body').append('<textarea id="of_plugin"></textarea>');
      tinymce.init(cama_get_tinymce_settings({ selector: '#of_plugin' }));
    JS
    wait_for_editor('of_plugin')

    markup = '<p>a</p><svg><style>x</style><p>b</p><style>y</style>END</svg><p>c</p>'
    expect(through_the_editor(markup, editor: 'of_plugin')).to eq("<p>a</p>\n<p>c</p>")
    expect(page.evaluate_script("tinymce.get('of_plugin').schema.getSpecialElements().style === window.ofPlugin"))
      .to be(true)
  end
end
