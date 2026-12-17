# frozen_string_literal: true

# A browser ignores one line feed directly after the start tag of a pre or textarea element. TinyMCE
# wrote the text of such an element as its document holds it. So a save in a text editor removed one
# line feed from the start of that text. An empty first line went from the page. The setup of
# Camaleon now writes one more line feed there. The editor runs in the browser, so a request spec
# cannot show this.
RSpec.describe 'A line feed at the start of a pre element in the text editor of a post', :js do
  include_context 'with the content editor of a post'

  it 'keeps an empty first line of a pre element, also after a second save' do
    open_editor_as
    content = "<pre>\n\nabc</pre>"
    stored = through_the_editor(content)

    expect(stored).to eq(content)
    expect(through_the_editor(stored)).to eq(content)
    expect(through_the_editor("<pre>\n\n\n  abc\ndef</pre>")).to eq("<pre>\n\n\n  abc\ndef</pre>")
  end

  it 'keeps an empty first line of a pre element for a role with no permission for markup that can run' do
    open_editor_as_writer
    content = "<pre>\n\nabc</pre>"
    stored = through_the_editor(content)

    expect(stored).to eq(content)
    expect(through_the_editor(stored)).to eq(content)
  end

  # A browser ignores one line feed there, so the document of the editor does not hold it. The
  # editor marks the element when it reads the markup, and writes the line feed again at a save.
  it 'keeps one line feed after the start tag for a role with no permission for markup that can run' do
    open_editor_as_writer

    ["<pre>\nabc</pre>", "<pre>\n<strong>x</strong></pre>", "<p><textarea>\nabc</textarea></p>",
     "<pre class=\"c\">\n  a\nb</pre>", '<pre>abc</pre>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
  end

  it 'keeps one line feed after the start tag for a trusted role, also after a second save' do
    open_editor_as

    ["<pre>\nabc</pre>", "<pre>\n<strong>x</strong></pre>", "<p><textarea>\nabc</textarea></p>",
     "<pre class=\"c\">\n  a\nb</pre>", '<pre>abc</pre>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
  end

  # A line feed can come as a carriage return and a line feed. Before a code element, the editor of
  # a trusted role reads that line feed from a text of its own. It tested only one letter of it.
  it 'keeps one line feed that a carriage return starts, before a code element in a pre element' do
    open_editor_as

    expect(through_the_editor("<pre>\r\n<code>x</code>\n y</pre>")).to eq("<pre>\n<code>x</code>\n y</pre>")
  end

  # TinyMCE removes an element with no content of some kinds, such as a b element. A line feed
  # after such an element at the start of a pre element is then the first text, and it is content.
  it 'keeps the line feeds after an element with no content at the start of a pre element' do
    open_editor_as

    { "<pre><b></b>\n\nx</pre>" => "<pre>\n\n\nx</pre>",
      "<pre><em>\n</em>y</pre>" => "<pre>\n\ny</pre>" }.each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  it 'keeps the line feeds after an element with no content in a pre element for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor("<pre><b></b>\n\nx</pre>")).to eq("<pre>\n\n\nx</pre>")
    expect(through_the_editor("<pre>\n\n\nx</pre>")).to eq("<pre>\n\n\nx</pre>")
  end

  # A browser keeps a line feed directly after the start tag of an SVG or a MathML element. With one
  # more line feed at each save, the text of such an element got a new line each time.
  it 'adds no line feed to a textarea element in an svg or math element' do
    open_editor_as

    ["<p><svg><textarea>\nq</textarea></svg></p>", "<p><math><textarea>\nq</textarea></math></p>",
     "<p><svg><math><mi><textarea>\nq</textarea></mi></math></svg></p>"].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
  end

  # The Formats menu gives the pre element another name and keeps its attributes.
  it 'leaves no mark of the editor when a format command changes the pre element to a paragraph' do
    open_editor_as_writer
    stored = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<pre>\\nabc</pre>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
        editor.execCommand('FormatBlock', false, 'p');
        return editor.getContent();
      })()
    JS

    expect(stored).to eq('<p>abc</p>')
  end

  # TinyMCE compares a stored undo level with the markup of its document. A stored level with one
  # more line feed made each first key a change, also a key that changes nothing.
  it 'reports no change after a key that changes nothing in content with an empty first line' do
    open_editor_as
    state = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), changes = 0;
        editor.setContent('<pre>\\n\\nfirst</pre>');
        editor.undoManager.clear();
        editor.undoManager.add();
        editor.setDirty(false);
        editor.on('change', function () { changes++; });
        editor.fire('keydown', { keyCode: 27 });
        editor.fire('keyup', { keyCode: 27 });
        return [changes, editor.isDirty(), editor.undoManager.hasUndo()];
      })()
    JS

    expect(state).to eq([0, false, false])
  end

  # TinyMCE compares two undo levels as a browser reads them, and a browser ignores that line feed. So TinyMCE
  # saw no change, and an undo did not bring the line back.
  it 'adds an undo level at the delete of an empty first line of a pre element' do
    open_editor_as_writer
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<pre>\\n\\nabc</pre>');
      editor.undoManager.clear();
      editor.undoManager.add();
      editor.setDirty(false);
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 0);
    JS
    levels = "tinymce.get('post_content').undoManager"
    state = lambda do
      page.evaluate_script("[tinymce.get('post_content').getContent(), #{levels}.hasUndo(), #{levels}.data.length]")
    end

    # The second time, the undo manager also holds the level that the undo left.
    2.times do
      page.driver.browser.action.send_keys(:delete).perform
      expect(state.call).to eq(["<pre>\nabc</pre>", true, 2])
      page.execute_script("#{levels}.undo()")
      expect(state.call).to eq(["<pre>\n\nabc</pre>", false, 2])
      page.execute_script(<<~JS)
        var editor = tinymce.get('post_content');
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 0);
      JS
    end
    expect(page.evaluate_script("tinymce.get('post_content').isDirty()")).to be(true)
    expect(page.evaluate_script("#{levels}.data.map(function (level) { return level.content; }).join()"))
      .not_to include('<!--')
  end

  # A plugin can call the add method again in its BeforeAddUndo listener, and stop that inner call.
  it 'keeps no comment in an undo level when a later listener adds a level in the add call' do
    open_editor_as_writer
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content'), inner = false;
      editor.on('BeforeAddUndo', function (e) {
        if (inner) { e.preventDefault(); return; }
        inner = true;
        try { editor.undoManager.add(); } finally { inner = false; }
      });
      editor.setContent('<pre>\\n\\nabc</pre>');
      editor.undoManager.clear();
      editor.undoManager.add();
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 0);
    JS
    levels = "tinymce.get('post_content').undoManager"

    page.driver.browser.action.send_keys(:delete).perform
    expect(page.evaluate_script("[#{levels}.hasUndo(), #{levels}.data.length]")).to eq([true, 2])
    expect(page.evaluate_script("#{levels}.data.map(function (level) { return level.content; }).join()"))
      .not_to include('<!--')
    page.execute_script("#{levels}.undo()")
    expect(page.evaluate_script("tinymce.get('post_content').getContent()")).to eq("<pre>\n\nabc</pre>")
  end

  # TinyMCE keeps each undo level as the markup of its document, and a browser reads that markup
  # again at an undo. So an undo of another change removed one line feed from an empty first line.
  it 'keeps an empty first line of a pre element after an undo and a redo of another change' do
    open_editor_as_writer
    after_undo, after_redo = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), results = [];
        editor.setContent('<pre>\\n\\nabc</pre><p>x</p>');
        editor.undoManager.clear();
        editor.undoManager.add();
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector('p').firstChild, 1);
        editor.insertContent('Z');
        editor.undoManager.add();
        editor.undoManager.undo();
        results.push(editor.getContent());
        editor.undoManager.redo();
        results.push(editor.getContent());
        return results;
      })()
    JS

    expect(after_undo).to eq("<pre>\n\nabc</pre>\n<p>x</p>")
    expect(after_redo).to eq("<pre>\n\nabc</pre>\n<p>xZ</p>")
  end

  # TinyMCE keeps the undo levels of content with an iframe element in parts, and writes them with no event.
  it 'keeps an empty first line of a pre element at an undo in content with an iframe element' do
    open_editor_as
    contents = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), contents = [];
        editor.setContent('<p><iframe src="about:blank"></iframe></p><pre>\\n\\nabc</pre>');
        editor.undoManager.clear();
        editor.undoManager.add();
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector('pre').lastChild, 2);
        editor.insertContent('Z');
        editor.undoManager.add();
        editor.undoManager.undo();
        contents.push(editor.getContent());
        editor.undoManager.redo();
        contents.push(editor.getContent());
        return contents;
      })()
    JS

    expect(contents.first).to end_with("<pre>\n\nabc</pre>")
    expect(contents.last).to end_with("<pre>\n\naZbc</pre>")
  end

  # A paste of a URL over a selected text makes a link of that text. The paste plugin runs it in the extra
  # method of the undo manager, which writes an undo level into the document again.
  it 'keeps an empty first line of a pre element at a paste of a URL over a selected text' do
    open_editor_as
    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<pre>\\n\\nabc</pre><p>link text</p>');
        editor.undoManager.clear();
        editor.undoManager.add();
        editor.focus();
        var text = editor.getBody().querySelector('p').firstChild, range = editor.dom.createRng();
        range.setStart(text, 0);
        range.setEnd(text, 4);
        editor.selection.setRng(range);
        editor.execCommand('mceInsertClipboardContent', false, { content: 'https://example.com/x' });
        return editor.getContent();
      })()
    JS

    expect(content).to eq(%(<pre>\n\nabc</pre>\n<p><a href="https://example.com/x">link</a> text</p>))
  end

  # At a reset of the form, TinyMCE writes the markup that its document had at the start, and a browser
  # reads that markup again. The Cancel command of the save plugin reads the same markup.
  it 'keeps an empty first line of a pre element at a reset of the form and at the Cancel command' do
    open_editor_as
    page.execute_script(<<~JS)
      tinymce.get('post_content').remove();
      document.getElementById('post_content').value = '<pre>\\n\\nabc</pre>';
      tinymce.init(cama_get_tinymce_settings({ selector: '#post_content' }));
    JS
    wait_for_editor
    contents = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), contents = [];
        [function () { editor.fire('reset'); }, function () { editor.execCommand('mceCancel'); }].forEach(function (run) {
          editor.setContent('<p>other</p>');
          run();
          contents.push(editor.getContent());
        });
        return contents;
      })()
    JS

    expect(contents).to eq(["<pre>\n\nabc</pre>"] * 2)
  end

  # A browser keeps a line feed at the start of a textarea element in an svg element. So the markup
  # of an undo level gets no second one there.
  it 'adds no line feed to a textarea element in an svg element at an undo of another change' do
    open_editor_as
    after_undo = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p><svg><textarea>\\nq</textarea></svg></p><p>x</p>');
        editor.undoManager.clear();
        editor.undoManager.add();
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().lastChild.firstChild, 1);
        editor.insertContent('Z');
        editor.undoManager.add();
        editor.undoManager.undo();
        return editor.getContent();
      })()
    JS

    expect(after_undo).to eq("<p><svg><textarea>\nq</textarea></svg></p>\n<p>x</p>")
  end

  it 'keeps two line feeds at the start of a textarea element' do
    open_editor_as

    expect(through_the_editor("<p><textarea>\n\nabc</textarea></p>")).to eq("<p><textarea>\n\nabc</textarea></p>")
  end

  # A paste event with the markup, after the content of the editor.
  def paste_after_content(markup)
    page.evaluate_async_script(<<~JS, markup)
      var done = arguments[1], editor = tinymce.get('post_content');
      editor.setContent('<p>written</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      var clipboard = new DataTransfer();
      clipboard.setData('text/html', arguments[0]);
      editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
      setTimeout(function () { done(editor.getContent()); }, 100);
    JS
  end

  # With such a listener, the paste plugin puts the paste into a document of its own, and reads the
  # markup back. That document does not hold the line feed that a browser ignores.
  it 'keeps an empty first line of a pasted pre element when a page has a PastePostProcess listener' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")

    expect(paste_after_content("<pre>\n\nabc</pre>")).to include("<pre>\n\nabc</pre>")
    expect(paste_after_content("<pre>\n\nabc</pre>")).to include("<pre>\n\nabc</pre>")
  end

  # The paste listener of Camaleon writes one more line feed after such a start tag in the text of
  # the paste. The markup that the paste plugin reads back then holds the line feed of the paste.
  it 'keeps one line feed at the start of a pasted pre element when a page has a PastePostProcess listener' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")

    expect(paste_after_content("<pre>\nabc</pre>")).to include("<pre>\nabc</pre>")
    expect(paste_after_content("<p><textarea class=\"a\">\nabc</textarea></p>"))
      .to include("<textarea class=\"a\">\nabc</textarea>")
    expect(paste_after_content('<pre>abc</pre>')).to include('<pre>abc</pre>')
  end

  it 'keeps one line feed at the start of a pasted pre element for a role that is not trusted' do
    open_editor_as_writer
    page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")

    expect(paste_after_content("<pre>\nabc</pre>")).to include("<pre>\nabc</pre>")
  end

  # The parser of the paste plugin removes the b element before the editor reads the paste. The line feed
  # after it was then directly after the start tag, where a browser ignores it.
  it 'keeps the line feeds after an element with no content in a pasted pre element, for a trusted role' do
    open_editor_as

    expect(paste_after_content("<pre><b></b>\nabc</pre>")).to include("<pre>\n\nabc</pre>")
    expect(paste_after_content("<pre><b></b>\r\nabc</pre>")).to include("<pre>\n\nabc</pre>")
    expect(paste_after_content("<pre><code>a</code>\nb</pre>")).to include("<pre><code>a</code>\nb</pre>")
    expect(paste_after_content("<pre><b></b>\n<code>a</code> b</pre>")).to include("<pre>\n\n<code>a</code> b</pre>")
  end

  it 'keeps the line feeds after an element with no content in a pasted pre element, for another role' do
    open_editor_as_writer

    2.times do
      expect(paste_after_content("<pre><b></b>\n\nabc</pre>")).to include("<pre>\n\n\nabc</pre>")
      expect(paste_after_content("<pre><b></b>\n<code>a</code> b</pre>")).to include("<pre>\n\n<code>a</code> b</pre>")
      page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")
    end
  end

  # The paste filter of that role removes the script element with no question.
  it 'keeps the line feed after a script element that the paste filter removes from a pre element' do
    open_editor_as_writer

    expect(paste_after_content("<pre><script>x()</script>\nabc</pre>")).to include("<pre>\n\nabc</pre>")
    # In lower case, the letter U+0130 has two characters. So a place in that copy is no place in the paste.
    expect(paste_after_content("<p>İstanbul</p><pre><script>x()</script>\nabc</pre>")).to include("<pre>\n\nabc</pre>")
  end

  # A browser reads such a reference as a line feed, and ignores the first one.
  it 'keeps the line feeds that a character reference gives in a pasted pre or textarea element' do
    open_editor_as

    2.times do
      expect(paste_after_content('<pre>&#10;&#10;abc</pre>')).to include("<pre>\n\nabc</pre>")
      expect(paste_after_content("<pre>&##{'0' * 40}10;&#10;abc</pre>")).to include("<pre>\n\nabc</pre>")
      ['&#10;', "&##{'0' * 40}10;"].each do |first|
        expect(paste_after_content("<p><textarea>#{first}&#10;abc</textarea></p>"))
          .to include("<textarea>\n\nabc</textarea>")
      end
      page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")
    end
  end

  # The editor of another role removes the svg element. The textarea element is then an HTML element, and
  # a browser ignores the line feed after its start tag.
  it 'keeps two line feeds of a pasted textarea element in an svg element for a role that is not trusted' do
    open_editor_as_writer
    page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")

    expect(paste_after_content("<p><svg><textarea>\n\nabc</textarea></svg></p>"))
      .to include("<textarea>\n\nabc</textarea>")
  end

  it 'keeps an empty first line of a pasted pre element when a page has no PastePostProcess listener' do
    open_editor_as

    expect(paste_after_content("<pre>\n\nabc</pre>")).to include("<pre>\n\nabc</pre>")
  end

  it 'adds no line feed when the text of the pre element starts with another character' do
    open_editor_as

    expect(through_the_editor("<pre>abc\n\ndef</pre>")).to eq("<pre>abc\n\ndef</pre>")
    expect(through_the_editor("<pre><strong>\nx</strong></pre>")).to eq("<pre><strong>\nx</strong></pre>")
  end
end
