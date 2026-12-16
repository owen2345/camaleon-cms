# frozen_string_literal: true

# The paste plugin of TinyMCE writes a paste of plain text as markup. It writes a br element for
# each line feed, and a block for each empty line. The parser of TinyMCE then removes the indent of
# each line. In a pre element, each line feed and each indent is content. So a paste of plain text
# with the caret in a pre element now goes in as text. The editor runs in the browser, so a request
# spec cannot show this.
RSpec.describe 'A paste of plain text into a pre element in the text editor of a post', :js do
  include_context 'with the content editor of a post'

  let(:lines) { "l1\n  l2\n\n\tl3" }

  # Puts the caret after the first character of the element, and sends a paste event with the data.
  # With "after", the caret goes after the first character of the text after that element. The paste
  # plugin inserts a paste with no markup in a timer, so the content comes from a later timer.
  def paste_at_caret(content, selector, type, data, after: nil)
    page.evaluate_async_script(<<~JS, content, selector, type, data, after)
      var done = arguments[5], editor = tinymce.get('post_content'), body;
      editor.setContent(arguments[0]);
      editor.undoManager.clear();
      editor.undoManager.add();
      editor.focus();
      body = editor.getBody();
      var after = arguments[4] && body.querySelector(arguments[4]).nextSibling;
      editor.selection.setCursorLocation(after || body.querySelector(arguments[1]).firstChild, 1);
      var clipboard = new DataTransfer();
      clipboard.setData(arguments[2], arguments[3]);
      editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
      setTimeout(function () { done(editor.getContent()); }, 100);
    JS
  end

  def editor_content
    page.evaluate_script("tinymce.get('post_content').getContent()")
  end

  it 'keeps each line feed, each indent and an empty line of the text' do
    open_editor_as

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/plain', lines)).to eq("<pre>al1\n  l2\n\n\tl3b</pre>")
  end

  it 'keeps the lines of pasted text for a role with no permission for markup that can run' do
    open_editor_as_writer

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/plain', lines)).to eq("<pre>al1\n  l2\n\n\tl3b</pre>")
  end

  it 'writes each markup character of the text as text' do
    open_editor_as
    pasted = paste_at_caret('<pre>ab</pre>', 'pre', 'text/plain', "<b>x</b> &\n</pre><script>a()</script>")

    expect(pasted).to eq("<pre>a&lt;b&gt;x&lt;/b&gt; &amp;\n&lt;/pre&gt;&lt;script&gt;a()&lt;/script&gt;b</pre>")
    elements = "tinymce.get('post_content').getBody().querySelectorAll('pre *, script').length"
    expect(page.evaluate_script(elements)).to eq(0)
  end

  it 'removes the pasted text in one undo step' do
    open_editor_as
    paste_at_caret('<pre>ab</pre>', 'pre', 'text/plain', lines)
    page.execute_script("tinymce.get('post_content').undoManager.undo()")

    expect(editor_content).to eq('<pre>ab</pre>')
  end

  # The call that puts the text into the document does not scroll. The caret of a long paste was
  # then outside the visible part of the editor.
  it 'scrolls to the caret after a paste of text that is longer than the visible part' do
    open_editor_as
    text = Array.new(150) { |number| "line #{number}" }.join("\n")

    paste_at_caret('<pre>ab</pre>', 'pre', 'text/plain', text)
    top, height, visible = page.evaluate_script(<<~JS)
      (function () {
        var view = tinymce.get('post_content').getDoc().scrollingElement;
        return [view.scrollTop, view.scrollHeight, view.clientHeight];
      })()
    JS

    expect(height).to be > visible * 2
    expect(top).to be > height - (visible * 2)
  end

  it 'pastes the text into a code element in a pre element' do
    open_editor_as

    expect(paste_at_caret('<pre>a<code>bc</code>d</pre>', 'code', 'text/plain', "X\n  Y"))
      .to eq("<pre>a<code>bX\n  Yc</code>d</pre>")
  end

  it 'pastes a text of the paste command as text' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<pre>ab</pre>');
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
      editor.execCommand('mceInsertClipboardContent', false, { text: 'c1\\n  c2' });
    JS

    expect(editor_content).to eq("<pre>ac1\n  c2b</pre>")
  end

  # The paste plugin writes the blocks of pasted text with the forced_root_block setting of the
  # page. The paste listener reads that setting to know a paste of plain text.
  it 'pastes the text as text in an editor of a page with another forced_root_block setting' do
    open_editor_as
    paste_with = lambda do |id, settings|
      page.execute_script(<<~JS, id, settings)
        $('<textarea></textarea>').attr('id', arguments[0]).appendTo('body');
        tinymce.init(cama_get_tinymce_settings($.extend({ selector: '#' + arguments[0] }, arguments[1])));
      JS
      wait_until do
        page.evaluate_script('!!(tinymce.get(arguments[0]) && tinymce.get(arguments[0]).initialized)', id)
      end
      page.evaluate_async_script(<<~JS, id, lines)
        var done = arguments[2], editor = tinymce.get(arguments[0]);
        editor.setContent('<pre>ab</pre>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector('pre').firstChild, 1);
        var clipboard = new DataTransfer();
        clipboard.setData('text/plain', arguments[1]);
        editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
        setTimeout(function () { done(editor.getContent()); }, 100);
      JS
    end

    expect(paste_with.call('div_editor', { forced_root_block: 'div', forced_root_block_attrs: { class: 'x' } }))
      .to eq("<pre>al1\n  l2\n\n\tl3b</pre>")
    expect(paste_with.call('no_block_editor', { forced_root_block: false })).to eq("<pre>al1\n  l2\n\n\tl3b</pre>")
  end

  it 'keeps the rule of TinyMCE for plain text outside a pre element' do
    open_editor_as

    expect(paste_at_caret('<p>ab</p>', 'p', 'text/plain', "l1\n  l2\nl3")).to eq('<p>al1<br />l2<br />l3b</p>')
  end

  # TinyMCE parses markup that goes in at the caret two times, and the second time with no pre
  # element around it. The paste plugin parses a paste too. Lines of pasted code then became one
  # line.
  it 'keeps the lines of pasted markup that holds no block element' do
    open_editor_as

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<span class=\"k\">l1\n  l2</span>\nl3"))
      .to eq("<pre>a<span class=\"k\">l1\n  l2</span>\nl3b</pre>")
  end

  it 'keeps the lines of markup with no block element for a role with no permission for markup that can run' do
    open_editor_as_writer

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<span class=\"k\">l1\n  l2</span>\nl3"))
      .to eq("<pre>a<span class=\"k\">l1\n  l2</span>\nl3b</pre>")
  end

  # The parser of TinyMCE ends its state for white space at the end tag of a code element in a pre
  # element. Each editor keeps the white space after that end tag.
  it 'stores the lines after a code element for a role with no trust' do
    open_editor_as_writer

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<code>k</code>\n  y\n  z"))
      .to eq("<pre>a<code>k</code>\n  y\n  zb</pre>")
    expect(paste_at_caret("<pre>x<code>k</code>\n  y</pre>", 'pre', 'text/plain', "1\n  2"))
      .to eq("<pre>x1\n  2<code>k</code>\n  y</pre>")
    expect(paste_at_caret('<pre>x<code>k</code>ab</pre>', 'pre', 'text/plain', "1\n  2", after: 'code'))
      .to eq("<pre>x<code>k</code>a1\n  2b</pre>")
    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', '<div><code>k</code>1</div><div>2</div><div>3</div>'))
      .to match(%r{<code>k</code>1\n2\n3})
  end

  # The table plugin puts a pasted table into a table cell with no parse. So the texts of the editor
  # for the white space of the paste stayed in the document.
  it 'leaves no text of the editor in the document after a paste of a table into a table cell' do
    open_editor_as
    table = "<table><tbody><tr><td><pre>a\n<code>b</code>\n  c</pre></td></tr></tbody></table>"

    expect(paste_at_caret('<table><tbody><tr><td>cell</td></tr></tbody></table>', 'td', 'text/html', table))
      .to include("<pre>a\n<code>b</code>\n  c</pre>")
    expect(page.evaluate_script("tinymce.get('post_content').getBody().innerHTML")).not_to match(/cama-(ws|in)-/)
  end

  it 'leaves no text of the editor after a paste of a table into a table cell for a role that is not trusted' do
    open_editor_as_writer
    table = "<table><tbody><tr><td><pre>a\n<code>b</code>\n  c</pre></td></tr></tbody></table>"

    expect(paste_at_caret('<table><tbody><tr><td>cell</td></tr></tbody></table>', 'td', 'text/html', table))
      .to include("<pre>a\n<code>b</code>\n  c</pre>")
    expect(page.evaluate_script("tinymce.get('post_content').getBody().innerHTML")).not_to match(/cama-(ws|in)-/)
  end

  it 'keeps the white space of markup that a command inserts' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<pre>ab</pre>');
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
      editor.insertContent('x\\n  <b>z</b>\\n');
    JS

    expect(editor_content).to eq("<pre>ax\n  <strong>z</strong>\nb</pre>")
  end

  # setContent replaces the whole content, so its markup does not go into the pre element. The
  # document of the editor then holds no white space that TinyMCE removes.
  it 'keeps the rule of TinyMCE for new content of the editor when the caret is in a pre element' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<pre>ab</pre>');
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
      editor.setContent('  x   y\\n  <b>z</b>  ');
    JS

    expect(page.evaluate_script("tinymce.get('post_content').getContent({ format: 'raw' })"))
      .to eq('<p>x y <strong>z</strong></p>')
  end

  # TinyMCE cannot put a block element into a pre element: it splits the pre element. Code that is
  # copied from an editor has a div element for each line, and a br element for an empty line.
  it 'pastes markup whose blocks are div and p elements as lines' do
    open_editor_as
    code = '<div class="c"><div><span class="k">def</span> a</div><div><span>    </span>b</div><br><div>c</div></div>'

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', code))
      .to eq("<pre>a<span class=\"k\">def</span> a\n<span>    </span>b\n\ncb</pre>")
    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<div class=\"a\">l1</div>\n<div>  l2</div>"))
      .to eq("<pre>al1\n  l2b</pre>")
    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html',
                          '<div class="a">l1</div><div><br></div><div>l3<br></div>'))
      .to eq("<pre>al1\n\nl3\nb</pre>")
  end

  # Chrome puts a meta element before the markup of each copied selection. The paste plugin removes
  # that element, so it starts no line.
  it 'starts no line for a meta element before the blocks of a paste' do
    open_editor_as

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<meta charset='utf-8'><div>one</div><div>two</div>"))
      .to eq("<pre>aone\ntwob</pre>")
  end

  # The white space between the tags of two blocks is formatting of the markup.
  it 'gives a p element an empty line, and no line for white space between two blocks' do
    open_editor_as

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html',
                          "<div class=\"k\">\n  <p>one  1</p>\n  <p>two</p>\n</div>"))
      .to eq("<pre>aone  1\n\ntwob</pre>")
  end

  it 'pastes markup with blocks as lines for a role with no permission for markup that can run' do
    open_editor_as_writer

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<div class=\"a\">l1</div>\n<div>  l2</div>"))
      .to eq("<pre>al1\n  l2b</pre>")
  end

  # A code block of a page is a pre element, often with a code element in it. In a pre element,
  # each white-space character is content, except one line feed directly after the start tag.
  it 'pastes a pre element as its lines' do
    open_editor_as

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<pre class=\"x\">\n  l1\n\nl2\n</pre>"))
      .to eq("<pre>a  l1\n\nl2\nb</pre>")
    code = "<pre class=\"x\"><code class=\"js\">a = 1;\n  b = <span class=\"n\">2</span>;\n</code></pre>"
    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', code))
      .to eq("<pre>aa = 1;\n  b = <span class=\"n\">2</span>;\nb</pre>")
  end

  # The editor of a trusted role writes the white space of a pre element that holds a code element
  # as texts with a mark. The editor makes the lines of a paste from the markup without those texts.
  it 'adds no empty line between two pasted pre elements that hold a code element' do
    open_editor_as
    code = "<pre><code>l1\nl2\n</code></pre><pre><code>l3\n</code></pre>"

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', code)).to eq("<pre>al1\nl2\nl3\nb</pre>")
  end

  it 'pastes a list, a table and a heading as lines' do
    open_editor_as
    list = "<ul class=\"a\">\n  <li>one</li>\n  <li>two <b>2</b></li>\n</ul>"
    table = '<table class="t"><tbody><tr><th>a</th><th>b</th></tr><tr><td>c  1</td><td>d</td></tr></tbody></table>'

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', list)).to eq("<pre>aone\ntwo <strong>2</strong>b</pre>")
    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', table)).to eq("<pre>aa\tb\nc  1\tdb</pre>")
    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', "<h2 class=\"h\">T</h2>\n<p>one</p>"))
      .to eq("<pre>aT\n\noneb</pre>")
  end

  it 'pastes a list as lines for a role with no permission for markup that can run' do
    open_editor_as_writer

    expect(paste_at_caret('<pre>ab</pre>', 'pre', 'text/html', '<ul class="a"><li>one</li><li>two</li></ul>'))
      .to eq("<pre>aone\ntwob</pre>")
  end

  it 'keeps the rule of TinyMCE for div elements that a command inserts' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<pre>ab</pre>');
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
      editor.insertContent('<div class="a">l1</div><div>l2</div>');
    JS

    expect(editor_content.delete("\n")).to eq('<pre>a</pre><div class="a">l1</div><div>l2</div><pre>b</pre>')
  end

  it 'keeps the rule of TinyMCE for markup that goes into a p element' do
    open_editor_as

    expect(paste_at_caret('<p>ab</p>', 'p', 'text/html', "<span class=\"k\">l1\n  l2</span>\nl3"))
      .to eq('<p>a<span class="k">l1 l2</span> l3b</p>')
  end
end
