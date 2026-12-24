# frozen_string_literal: true

# After "<!--" and then "<script" in the text of a script element, a browser reads the next "</script>" as
# a part of that text. TinyMCE ended the element there. So the text editor of a trusted role stored the
# script cut at that place, and the rest of the text became content. Each text editor now ends a script
# element where a browser ends it.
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

  it 'ends the script element at the first end tag when the text starts no second script in a comment' do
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

  it 'keeps a script element of an svg element with such a comment for a trusted role, also at a second save' do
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

  # A start tag such as "<p>" ends an svg element, and the script element in it. So does an end tag of an
  # element around the script element.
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
      '<svg><script><!-- x' => '<svg><script><!-- x--></script></svg>' }.each do |markup, stored|
      first = through_the_editor("<p>a</p>#{markup}")

      expect(first).to eq("<p>a</p>\n<p>#{stored}</p>")
      expect(through_the_editor(first)).to eq(first)
    end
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

  # camaleon_editor gives the schema an object of its own for the end of a script element. The object of this
  # example ends the element only at "</script>END".
  it 'reads content with the object that a plugin sets in a later PreInit listener, but not a paste' do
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
end
