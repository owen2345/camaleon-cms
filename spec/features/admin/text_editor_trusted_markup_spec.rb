# frozen_string_literal: true

# TinyMCE removes from the content what its rules do not permit, and it does so at each save too.
# The save scan lets some roles store markup that can run, such as an onerror attribute, a script
# element and a javascript: URL. So the editor of such a role removed markup that the role wrote or
# chose to keep in a paste. The editor of a trusted role now keeps each element, each attribute and
# each script URL. The editor of another role keeps its rules.
#
# The editor runs in the browser, so a request spec cannot show this.
RSpec.describe 'The markup that the text editor of a trusted role keeps', :js do
  include_context 'with the content editor of a post'

  let(:markup) do
    '<p>text <b>bold</b> <img src="/favicon.ico" alt="" onerror="a()" /></p><script>b()</script>' \
      '<p><a href="javascript:c()">link</a></p>' \
      '<p><iframe src="about:blank" srcdoc="&lt;b&gt;d&lt;/b&gt;"></iframe></p>' \
      '<style>.e { color: red; }</style><table><tbody><tr><td onclick="f()">cell</td></tr></tbody></table>' \
      '<p><svg onload="g()"><use href="#h"></use></svg></p><p><custom-el data-x="1">i</custom-el></p>'
  end
  let(:kept) do
    ['<strong>bold</strong>', '<img src="/favicon.ico" alt="" onerror="a()" />', '<script>b()</script>',
     '<a href="javascript:c()">link</a>', 'srcdoc="&lt;b&gt;d&lt;/b&gt;"', '<style>.e { color: red; }</style>',
     '<td onclick="f()">cell</td>', '<svg onload="g()"><use href="#h"></use></svg>',
     '<custom-el data-x="1">i</custom-el>']
  end
  # Each text editor keeps a script URL of an attribute (text-editor-repeated-attributes), so the
  # editor of another role keeps it too. The save scan refuses it from that role.
  let(:removed) { /onerror|<script|srcdoc|<style|onclick|<svg|custom-el/ }

  # The content after a script puts the markup in at the caret. The caret is at the end of the
  # content, or after the first character of the element that the selector finds.
  def insert_at_caret(content, markup, caret: nil)
    page.evaluate_script(<<~JS, content, markup, caret)
      (function (content, markup, caret) {
        var editor = tinymce.get('post_content');
        editor.setContent(content);
        editor.focus();
        if (caret) {
          editor.selection.setCursorLocation(editor.getBody().querySelector(caret).firstChild, 1);
        } else {
          editor.selection.select(editor.getBody(), true);
          editor.selection.collapse(false);
        }
        editor.insertContent(markup);
        return editor.getContent().replace(/\\n/g, '');
      })(arguments[0], arguments[1], arguments[2])
    JS
  end

  it 'keeps each element, each attribute and each script URL for an administrator' do
    open_editor_as

    expect(through_the_editor(markup)).to include(*kept)
  end

  it 'keeps each element, each attribute and each script URL for a role with post_content_unfiltered_html' do
    open_editor_as_writer('post_content_unfiltered_html')

    expect(through_the_editor(markup)).to include(*kept)
  end

  it 'removes script markup for a role without post_content_unfiltered_html, and keeps a script URL' do
    open_editor_as_writer

    content = through_the_editor(markup)

    expect(content).to include('<strong>bold</strong>', '<img src="/favicon.ico" alt="" />',
                               '<a href="javascript:c()">link</a>')
    expect(content).not_to match(removed)
  end

  # An editor on a page that does not tell if the role is trusted, such as an editor of a plugin.
  it 'removes script markup in a field that the page does not mark, for a role with the permission' do
    open_editor_as_writer('post_content_unfiltered_html')
    page.execute_script(<<~JS)
      $('<textarea id="unmarked_editor"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '#unmarked_editor' }));
    JS
    wait_for_editor('unmarked_editor')
    content = through_the_editor(markup, editor: 'unmarked_editor')

    expect(content).to include('<strong>bold</strong>', '<img src="/favicon.ico" alt="" />', '<td>cell</td>')
    expect(content).not_to match(removed)
  end

  # A plugin can add a custom element to the schema of the editor after the setup of Camaleon.
  it 'keeps a custom element that a plugin adds to the schema after the setup of the editor' do
    open_editor_as
    page.execute_script(<<~JS)
      $('<textarea id="custom_editor"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({
        selector: '#custom_editor',
        init_instance_callback: function (editor) { editor.schema.addCustomElements('x-card'); }
      }));
    JS
    wait_for_editor('custom_editor')
    content = '<x-card class="a"><p>one</p></x-card>'

    expect(through_the_editor(content, editor: 'custom_editor').delete("\n")).to eq(content)
  end

  # A change of the child rules while the second set of rules applies went into that set. The rules
  # of TinyMCE lost it when the set ended.
  it 'keeps a child rule that a plugin adds in a node filter or in a PreProcess listener' do
    open_editor_as
    valid = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), schema = editor.schema;
        editor.parser.addNodeFilter('x-trigger', function () { schema.addValidChildren('+strong[div]'); });
        editor.on('PreProcess', function () { schema.addCustomElements('late-block'); });
        editor.setContent('<p>a</p><x-trigger>t</x-trigger>');
        editor.getContent();
        var valid = function (parent, child) { return schema.isValidChild(parent, child); };
        return [valid('strong', 'div'), valid('div', 'late-block'), valid('span', 'late-block')];
      })()
    JS

    expect(valid).to eq([true, true, false])
  end

  # A plugin can also give an element a list of attributes after the setup. That call replaced the
  # rule of the element, and the editor of a trusted role then removed each other attribute.
  it 'keeps each attribute of an element that a plugin adds with a list of attributes' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').schema.addValidElements('late-el[data-x],em[class]')")
    content = '<p><late-el data-x="1" class="k" onclick="x()">t</late-el> <em class="c" onclick="y()">z</em></p>'

    expect(through_the_editor(content)).to eq(content)
    # A rule with a wildcard in its element name is in a list that the setup cannot read.
    page.execute_script("tinymce.get('post_content').schema.addValidElements('x-*[foo]')")
    wild = '<p><x-a foo="1" bar="2" onclick="x()">t</x-a></p>'
    expect(through_the_editor(wild)).to eq(wild)
  end

  # The setValidElements method removes each rule of the schema, and with them the rules of a trusted role.
  it 'keeps each element and each attribute after a plugin replaces all the rules of the schema' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').schema.setValidElements('p,strong,img[src]')")

    ['<p><x-y class="k">a</x-y><img src="/favicon.ico" onerror="x()" /></p>', '<script>b()</script>',
     '<a href="/x"><div>c</div></a>'].each do |content|
      expect(through_the_editor(content).delete("\n")).to eq(content)
    end
    expect(page.evaluate_script("tinymce.get('post_content').schema.isValidChild('a', 'div')")).to be(false)
  end

  # TinyMCE puts a marker after an insert, and moves it into the last block when a span element is
  # a valid child there. A document reads the content of a noscript element as text, so a save
  # stored the marker.
  it 'stores no marker of TinyMCE after an insert that ends with a noscript element' do
    open_editor_as

    expect(insert_at_caret('<p>start</p>', '<p>x</p><noscript>plain text</noscript>'))
      .to eq('<p>start</p><p>x</p><p><noscript>plain text</noscript></p>')
  end

  # TinyMCE reads the content of these elements as text. With no end tag, that text took the marker too.
  it 'stores no marker of TinyMCE after an insert that ends in a raw text element with no end tag' do
    { open_editor_as: %w[textarea noscript video script], open_editor_as_writer: %w[textarea noscript video] }
      .each do |open_editor, names|
        send(open_editor)
        names.each do |name|
          expect(insert_at_caret('<p>w</p>', "<#{name}>AB")).to match(%r{\A<(p|div)>w<#{name}[^>]*>AB</#{name}></\1>\z})
        end
      end
    # An element with its end tag, and a tag with no end after it, stay as they are.
    expect(insert_at_caret('<p>w</p>', '<textarea>AB</textarea>c')).to eq('<p>w<textarea>AB</textarea>c</p>')
  end

  it 'stores no marker of TinyMCE after a noscript element for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(insert_at_caret('<p>start</p>', '<p>x</p><noscript>plain text</noscript>'))
      .to eq('<p>start</p><p>x</p><p><noscript>plain text</noscript></p>')
  end

  # camaleon_editor makes a script element a block for the markup of an insert. TinyMCE then moved its
  # marker into the text of the script, because the editor gave that element the rule of a div element.
  it 'stores no marker of TinyMCE in a script element that a plugin makes a block' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').schema.getBlockElements().script = {}")
    script = '<script>ready(1 < 2 && true);</script>'

    expect(insert_at_caret('<p>ab</p>', "<p>x</p>#{script}", caret: 'p')).to include("#{script}b</p>")
  end

  # camaleon_editor gives the schema an object of its own for the end of a script element. That object has
  # the exec method of a pattern, and it is no RegExp. The editor then read the text of a script as markup.
  it 'keeps the text of a script element when a plugin gives its own object for the end of that text' do
    open_editor_as
    page.execute_script(<<~JS)
      tinymce.get('post_content').schema.getSpecialElements().script = {
        lastIndex: 0,
        exec: function (markup) {
          var end = /<\\/script[^>]*>/gi;
          end.lastIndex = this.lastIndex;
          return end.exec(markup);
        }
      };
    JS
    content = %(<p>a</p><script>var s = "<pre><code>x</code></pre><div class='a' />text";</script>)

    expect(through_the_editor(content).delete("\n")).to eq(content)
  end

  # TinyMCE marks each element of an insert, and takes the marks off the document after it. It does
  # not read the content of a template element there, and its test for content does not either.
  it 'keeps a template element of an insert, and stores no mark of TinyMCE in it' do
    open_editor_as
    alpine = '<div x-data="{ a: 1 }"><template x-for="i in [1, 2]"><span x-text="i"></span></template></div>'

    expect(insert_at_caret('<p>one</p>', '<div><template><b>k</b></template></div>'))
      .to eq('<p>one</p><div><template><strong>k</strong></template></div>')
    expect(insert_at_caret('<p>one</p>', alpine)).to eq("<p>one</p>#{alpine}")
  end

  # TinyMCE keeps an empty paragraph after an inserted block that has no place for the caret. A save
  # stored it as a br element, or as an empty paragraph with the attributes of the first one.
  def content_after_a_line(after = '')
    page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p class="lead">one</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('InsertHorizontalRule');
        #{after}
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS
  end

  def expect_no_stored_paragraph_after_an_insert
    list = '<ul><li x-text="i"></li></ul>'

    expect(insert_at_caret('<p>one</p>', list)).to eq("<p>one</p>#{list}")
    expect(insert_at_caret('<blockquote><p>one</p></blockquote>', '<hr />'))
      .to eq('<blockquote><p>one</p><hr /></blockquote>')
    expect(insert_at_caret('<p>one</p>', '<hr /><p></p>')).to start_with('<p>one</p><hr /><br />')
    expect(insert_at_caret('<p>one</p>', '<p>two</p><!-- note -->')).to include('<!-- note -->')
    expect(content_after_a_line).to eq('<p class="lead">one</p><hr />')
    expect(page.evaluate_script("tinymce.get('post_content').getBody().lastChild.nodeName")).to eq('P')
    expect(content_after_a_line("editor.insertContent('two');"))
      .to eq('<p class="lead">one</p><hr /><p class="lead">two</p>')
    expect(content_after_a_line("editor.fire('keydown', { keyCode: 13 });"))
      .to eq('<p class="lead">one</p><hr /><p class="lead"></p><p class="lead"></p>')
    # A non-breaking space is content, also after a block.
    expect(insert_at_caret('<p>one</p>', '<div>two</div>&nbsp;')).to eq('<p>one</p><div>two</div><p>&nbsp;</p>')
    # TinyMCE makes a non-breaking space of a space at the end of an insert.
    expect(insert_at_caret('<p>one</p>', '<div>two</div> ')).to eq('<p>one</p><div>two</div>')
    expect(insert_at_caret('<p>one</p>', '<hr /><!-- note --> ')).to eq('<p>one</p><hr /><p><!-- note -->&nbsp;</p>')
    # Here the author wrote the non-breaking space, after the place of the insert.
    expect(insert_at_caret('<p>a&nbsp;</p>', '<hr /> ', caret: 'p')).to eq('<p>a</p><hr /><p>&nbsp;</p>')
    # TinyMCE puts an element for the caret there, and the text that the author types goes into it.
    expect(content_after_a_line("editor.execCommand('Bold');")).to eq('<p class="lead">one</p><hr />')
    typed = "editor.execCommand('Bold'); editor.dom.select('#_mce_caret strong')[0].firstChild.nodeValue += 'two';"
    expect(content_after_a_line(typed)).to eq('<p class="lead">one</p><hr /><p class="lead"><strong>two</strong></p>')
    # The Enter key in another paragraph does not make the empty paragraph a line of the author.
    enter = "editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 3);\n" \
            "editor.fire('keydown', { keyCode: 13 });"
    expect(content_after_a_line(enter)).to eq('<p class="lead">one</p><p class="lead"></p><hr />')
  end

  it 'stores no empty paragraph that an insert of a block leaves at the end' do
    open_editor_as

    expect_no_stored_paragraph_after_an_insert
    template = '<ul><template x-for="i in [1, 2]"><li x-text="i"></li></template></ul>'
    expect(insert_at_caret('<p>one</p>', template)).to eq("<p>one</p>#{template}")
  end

  it 'stores no empty paragraph that an insert leaves for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect_no_stored_paragraph_after_an_insert
    # TinyMCE removes this span element. Its attribute value holds the tag of a block, and the insert
    # holds no block, so the empty paragraph of the author stays.
    expect(insert_at_caret('<p>a</p><p></p>', '<span title="<div>"></span>')).to eq('<p>a</p><br />')
    expect(insert_at_caret('<p>a</p><p></p>', '<script>var a = "<div>";</script>')).to eq('<p>a</p><br />')
  end

  # With no place for text in the inserted block, TinyMCE moves the caret into the paragraph after it. That
  # paragraph can be an empty one of the author, which is no part of the insert.
  it 'keeps an empty paragraph of the author after a horizontal line that an insert puts before it' do
    open_editor_as

    expect(insert_at_caret('<p>a</p><p id="anchor"></p>', '<hr />', caret: 'p'))
      .to eq('<p>a</p><hr /><p id="anchor"></p>')
    expect(insert_at_caret('<blockquote><p>a</p></blockquote><p></p>', '<hr />', caret: 'p'))
      .to eq('<blockquote><p>a</p><hr /></blockquote><br />')
    # For a paragraph in a container, TinyMCE makes new elements of all paragraphs of that container.
    expect(insert_at_caret('<div><p>a</p><p class="k"></p></div>', '<hr />', caret: 'p'))
      .to eq('<div><p>a</p><hr /><p class="k"></p></div>')
    # TinyMCE removes the inserted element, and the caret stays in the paragraph of the author.
    expect(insert_at_caret('<p>a</p><p id="anchor"></p>', '<blockquote></blockquote>'))
      .to eq('<p>a</p><p id="anchor"></p>')
  end

  # TinyMCE gives the id attribute of a split paragraph to its last part. A save removed that part with the
  # attribute, and a link to the paragraph then had no target.
  it 'keeps the id attribute of a paragraph after an insert of a horizontal line at its end' do
    open_editor_as

    expect(insert_at_caret('<p id="x">one</p>', '<hr />')).to eq('<p id="x">one</p><hr />')
    # The attribute goes to no other paragraph of a container.
    expect(insert_at_caret('<blockquote><p>a</p><p id="x">b</p></blockquote>', '<hr />', caret: '#x'))
      .to eq('<blockquote><p>a</p><p id="x">b</p><hr /></blockquote>')
    # A save stores the empty part of a heading, with no id attribute.
    expect(insert_at_caret('<h2 id="x">one</h2>', '<hr />')).to eq('<h2 id="x">one</h2><hr /><h2>&nbsp;</h2>')
    expect(insert_at_caret('<p id="x">one</p>', '<hr />two')).to eq('<p id="x">one</p><hr /><p>two</p>')
    # With a paragraph after the block, TinyMCE keeps no last part, and it dropped the attribute.
    expect(insert_at_caret('<h2 id="x">a</h2><p>b</p>', '<p>new</p>', caret: 'h2'))
      .to eq('<h2 id="x">a</h2><p>new</p><p>b</p>')
    # An empty paragraph has no first part after the insert.
    expect(insert_at_caret('<p>a</p><p id="x"></p>', '<hr />')).to eq('<p>a</p><hr /><p id="x"></p>')
  end

  # Inserts the markup after the JavaScript code in "select" sets the selection.
  def insert_after(select, content, markup)
    page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), body = editor.getBody();
        editor.setContent(#{content.to_json});
        editor.focus();
        #{select}
        editor.insertContent(#{markup.to_json});
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS
  end

  # At an insert, TinyMCE and the browser can remove elements around the caret, or join them. A count of the
  # elements before and after the caret then took the empty part for a paragraph of the author, and the reverse.
  it 'tells the empty part of an insert from a paragraph of the author at each place of the caret' do
    open_editor_as

    # The browser removes a div element with no attribute when all its text goes.
    expect(insert_after('editor.selection.select(body, true);', '<div><p>ab</p></div>', '<hr />')).to eq('<hr />')
    # A comment after the paragraph is no place for the caret.
    expect(insert_at_caret('<p>a</p><!-- more -->', '<hr />', caret: 'p')).to eq('<p>a</p><hr /><!-- more -->')
    # TinyMCE does not split an li element that holds a text. The empty part goes into that element.
    expect(insert_at_caret('<ul><li>a</li></ul>', '<p>b<hr>', caret: 'li')).to eq('<ul><li>a<p>b</p><hr /></li></ul>')
    # With a space at its end, an insert leaves that part also before another paragraph.
    expect(insert_at_caret('<p>a</p><p>b</p>', '<hr /> ', caret: 'p')).to eq('<p>a</p><hr /><p>b</p>')
    expect(insert_at_caret('<p>a</p>', '<hr /><br> ')).to eq('<p>a</p><hr />')
    # With the caret between two blocks, the paragraph after it is one of the author.
    expect(insert_after('editor.selection.setCursorLocation(body, 1);', '<p>a</p><p class="k"></p>', '<hr />'))
      .to eq('<p>a</p><hr /><p class="k"></p>')
  end

  it 'leaves the id attribute of a split block on one element' do
    open_editor_as

    # A last part with content of the author keeps the attribute.
    expect(insert_at_caret('<p id="x">ab</p>', '<hr />', caret: 'p')).to eq('<p>a</p><hr /><p id="x">b</p>')
    expect(insert_at_caret('<p id="">a</p>', '<hr />')).to eq('<p id="">a</p><hr />')
    # An empty span element is no content. TinyMCE removes the other elements of this list when it splits the block.
    %w[span small abbr button x-el].each do |name|
      expect(insert_at_caret("<p id=\"x\">a<#{name}></#{name}></p>", '<hr />', caret: 'p'))
        .to eq('<p id="x">a</p><hr />')
    end
    expect(insert_at_caret('<p id="x">a<span class="k"></span></p>', '<hr />', caret: 'p'))
      .to eq('<p>a</p><hr /><p id="x"><span class="k"></span></p>')
    # With a br element after it, the empty span element stays in the last part.
    expect(insert_at_caret('<p id="x">a<span></span><br></p>', '<p>y</p>', caret: 'p'))
      .to eq('<p id="x">a</p><p>y</p><p><span></span></p>')
    expect(insert_at_caret("<p id=\"x\">\u{2003}</p>", '<hr />')).to eq('<p id="x">&emsp;</p><hr />')
    # TinyMCE removes the empty strong element beside the paragraph during the insert.
    beside = "body.firstChild.appendChild(editor.dom.create('strong'));\n" \
             "editor.selection.setCursorLocation(body.querySelector('#x').firstChild, 1);"
    expect(insert_after(beside, '<div><p id="x">a</p></div>', '<hr />')).to eq('<div><p id="x">a</p><hr /></div>')
    # After a delete of the selected content, the browser joins the paragraph after the table with the heading.
    to_the_cell = "var range = editor.dom.createRng(), cell = body.querySelector('td').firstChild;\n" \
                  "range.setStart(body.firstChild.firstChild, 1); range.setEnd(cell, cell.nodeValue.length);\n" \
                  'editor.selection.setRng(range);'
    table = '<h2 id="x">ab</h2><table><tbody><tr><td>cell</td></tr></tbody></table><p>next</p>'
    expect(insert_after(to_the_cell, table, '<hr />').scan('id="x"').length).to eq(1)
    # A paste of a list into an li element gave the attribute to the two parts of that element.
    in_the_item = "editor.selection.setCursorLocation(body.querySelector('#x').firstChild, 1);\n" \
                  "editor.execCommand('mceInsertClipboardContent', false, { content: '<ul><li>n</li></ul>' });"
    expect(insert_after(in_the_item, '<ul><li id="x">ab</li></ul>', ''))
      .to eq('<ul><li id="x">a</li><li>n</li><li>b</li></ul>')
  end

  # With the caret at the start, an insert tested each paragraph after it, and the browser counted the siblings for
  # each test. The speed of the machine changes each time, so the example compares two times of one document.
  it 'inserts a block at the start of a long document about as fast as at its end' do
    open_editor_as
    at_start, at_end = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), body = editor.getBody(), times = [[], []];
        editor.setContent(new Array(10001).join('<p>a</p>'));
        editor.focus();
        for (var run = 0; run < 6; run++) {
          editor.selection.setCursorLocation(run % 2 ? body.lastChild.firstChild : body.firstChild.firstChild, 1);
          var start = performance.now();
          editor.insertContent('<h2>b</h2>');
          times[run % 2].push(performance.now() - start);
        }
        return times.map(function (list) { return Math.min.apply(null, list); });
      })()
    JS

    expect(at_start).to be < at_end * 2
  end

  # TinyMCE fires no event after an insert that stops with an error.
  it 'leaves no attribute of its own in the document after an insert that stops with an error' do
    open_editor_as
    document = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<div><p>a</p><p>b</p></div>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector('p').firstChild, 1);
        editor.once('SetContent', function () { throw new Error('a listener of a plugin'); });
        try { editor.insertContent('<hr />'); } catch (error) {}
        return editor.getBody().innerHTML;
      })()
    JS

    expect(document).not_to include('data-cama-insert-')
  end

  it 'keeps an empty paragraph after an inserted horizontal line for another role' do
    open_editor_as_writer

    expect(insert_at_caret('<p>a</p><p id="anchor"></p>', '<hr />', caret: 'p'))
      .to eq('<p>a</p><hr /><p id="anchor"></p>')
    # A listener of a plugin can insert content during that insert.
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.on('BeforeExecCommand', function (e) {
        if (e.value === '<hr />') editor.insertContent('b');
      });
    JS
    expect(insert_at_caret('<p>a</p>', '<hr />')).to eq('<p>ab</p><hr />')
    expect(insert_at_caret('<p>a</p><p id="anchor"></p>', '<hr />', caret: 'p'))
      .to eq('<p>ab</p><hr /><p id="anchor"></p>')
  end

  # Each element name that the schema does not know got a second rule of its own. The two sets of
  # rules then had the square of the number of names. No example measures that time.
  it 'keeps each of 300 elements with a name that the schema does not know' do
    open_editor_as
    content = "<div>#{(1..300).map { |i| "<el-#{i} class=\"k\">t</el-#{i}>" }.join}</div>"

    expect(through_the_editor(content)).to eq(content)
  end

  # For the name "constructor", the schema of TinyMCE gives the Object function of the page as the rule.
  # The editor then wrote its attribute pattern to that function. TinyMCE stops with an error for the tag.
  it 'changes no function of the page for a tag with the name constructor' do
    open_editor_as
    changed = page.evaluate_script(<<~JS)
      (function () {
        try { tinymce.get('post_content').setContent('<constructor>x</constructor>'); } catch (error) {}
        return Object.prototype.hasOwnProperty.call(Object, 'attributePatterns');
      })()
    JS

    expect(changed).to be(false)
  end

  # TinyMCE puts a p element around a top-level node that is no block for it, at each change of the
  # selection. A save stored that p element, and Select all stopped with an error.
  it 'stores no p element around a top-level script, style, meta, title or param element' do
    open_editor_as
    content = ['<script src="/a.js"></script>', '<script>init()</script>', '<p>Text</p>', '<style>.a{}</style>',
               '<meta name="m" content="c" />', '<title>t</title>', '<param name="p" value="v" />'].join("\n")
    state = page.evaluate_script(<<~JS, content)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        editor.execCommand('SelectAll');
        editor.nodeChanged();
        return [editor.getBody().querySelectorAll('p[data-cama-root]').length, editor.getContent()];
      })(arguments[0])
    JS

    expect(state).to eq([2, content])
    # A p element of the author that holds only a script element stays.
    expect(through_the_editor("<p>\n<script>x()</script>\n</p>")).to eq("<p>\n<script>x()</script>\n</p>")
  end

  it 'keeps a non-breaking space beside a top-level script element in a paragraph' do
    open_editor_as
    stored = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<script>a()</script>');
        editor.focus();
        editor.nodeChanged();
        editor.selection.select(editor.getBody().firstChild, true);
        editor.selection.collapse(false);
        editor.insertContent('&nbsp;');
        return editor.getContent();
      })()
    JS

    expect(stored.delete("\n")).to eq('<p><script>a()</script>&nbsp;</p>')
    expect(through_the_editor(stored)).to eq(stored)
  end

  # TinyMCE copies the attributes of a paragraph at the Enter key, and so the mark of the editor. A save
  # then removed the empty lines of the author as the p element of the editor.
  it 'keeps the empty lines that the author makes after a top-level script element' do
    open_editor_as
    stored = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<script>a()</script>');
        editor.focus();
        editor.nodeChanged();
        editor.selection.select(editor.getBody().firstChild, true);
        editor.selection.collapse(false);
        editor.fire('keydown', { keyCode: 13 });
        editor.fire('keydown', { keyCode: 13 });
        return editor.getContent();
      })()
    JS

    expect(stored).to eq("<script>a()</script>\n<br />\n<br />")

    # After a horizontal line, the empty part is a copy of that p element too.
    stored = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<script>a()</script>');
        editor.focus();
        editor.nodeChanged();
        editor.selection.select(editor.getBody().firstChild, true);
        editor.selection.collapse(false);
        editor.insertContent('<hr>');
        editor.fire('keydown', { keyCode: 13 });
        return editor.getContent();
      })()
    JS
    expect(stored).to eq("<script>a()</script><hr />\n<br />\n<br />")
  end

  # The schema of TinyMCE has no child rule for an element that it does not know. TinyMCE then
  # moved a p or li element with no end tag out of such an element, and the element lost it.
  # - A browser ends a p element before a block. The end tag of that p element then makes an empty
  #   paragraph, and a save writes it as a br element.
  it 'keeps a p or li element with no end tag in an element that the schema does not know' do
    open_editor_as

    { '<my-widget><p>a<p>b</p></my-widget>' => '<my-widget><p>a</p><p>b</p></my-widget>',
      '<my-widget><li>a<li>b</li></my-widget>' => '<my-widget><li>a</li><li>b</li></my-widget>',
      '<my-widget><p>text<div>a</div></p></my-widget>' => '<my-widget><p>text</p><div>a</div><br /></my-widget>',
      '<p><svg><foreignObject><p>a<p>b</p></foreignObject></svg></p>' =>
        '<p><svg><foreignobject><p>a</p><p>b</p></foreignobject></svg></p>' }.each do |written, stored|
      expect(through_the_editor(written).delete("\n")).to eq(stored)
      expect(through_the_editor(stored).delete("\n")).to eq(stored)
    end
  end

  # The parser of TinyMCE reads only letters, digits, "_", ":" and "-" in an attribute name. It made
  # "click" of "@click", and two attributes of "x-on:click.prevent".
  it 'keeps an attribute name with other characters, also after a second save' do
    open_editor_as
    written = '<div @click="go()" x-on:click.prevent="y" :class="k" [hidden]="h" #ref="">t</div>' \
              '<script>var a = "<div @click=\\"a\\">";</script>' \
              '<p>mail @home <strong title="a @b c">x</strong><br @x="1" /></p>'

    content = through_the_editor(written).delete("\n")

    expect(content).to eq(written)
    expect(through_the_editor(content).delete("\n")).to eq(written)
    # A browser writes the letters A to Z of a name in lower case.
    expect(through_the_editor('<div @Click="A">t</div>')).to eq('<div @click="A">t</div>')
    expect(page.evaluate_script("tinymce.get('post_content').getBody().firstChild.getAttribute('@click')")).to eq('A')
  end

  it 'keeps an attribute name with other characters in an insert at the caret, and on a media element' do
    open_editor_as
    video = '<p><video src="a.mp4" width="300" height="150" @play="p"></video></p>'

    expect(insert_at_caret('<p>one</p>', '<span @click="i" x-on:a.b="c">in</span>'))
      .to eq('<p>one<span @click="i" x-on:a.b="c">in</span></p>')
    expect(through_the_editor(video).delete("\n")).to eq(video)
    expect(through_the_editor(through_the_editor(video)).delete("\n")).to eq(video)
  end

  it 'still changes an attribute name with other characters for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(through_the_editor('<div @click="go()">t</div>')).to eq('<div click="go()">t</div>')
  end

  # The editor gives the parser of TinyMCE a name that starts with data-cama-name- for such an
  # attribute. Content of another role can hold a name of that form with the codes of any name, and
  # the save scan permits it. The editor made an onerror attribute of the codes of "onerror", and
  # a script element of codes with a ">".
  describe 'an attribute whose name starts with data-cama-name-' do
    let(:codes) { ->(name) { name.each_char.map { |char| char.ord.to_s(16) }.join('-') } }

    # The content that the editor returns, and the number of onerror, onclick and script nodes in
    # its document.
    def through_the_editor_with_count(content, format: 'html')
      page.evaluate_script(<<~JS, content, format)
        (function (markup, format) {
          var editor = tinymce.get('post_content');
          editor.setContent(markup, { format: format });
          return [editor.getContent(), editor.getBody().querySelectorAll('[onerror], [onclick], script').length];
        })(arguments[0], arguments[1])
      JS
    end

    it 'stays under the same name, in the document of the editor and at a save' do
      open_editor_as
      handler = %(<p><img src="/favicon.ico" alt="" data-cama-name-zz-#{codes.call('onerror')}="a()" /></p>)
      markup = %(<p data-cama-name-zz-#{codes.call('x><script>b()</script><i y')}="1">text</p>)

      [handler, markup].each do |written|
        expect(through_the_editor_with_count(written)).to eq([written, 0])
        # The document gets the markup with no read by the parser. The save reads it.
        expect(through_the_editor_with_count(written, format: 'raw')).to eq([written, 0])
      end
    end

    it 'stays under the same name on a media element that the save makes from a placeholder' do
      open_editor_as
      name = "data-cama-name-zz-#{codes.call('onclick')}"
      placeholder = %(<p><img data-mce-object="video" data-mce-p-#{name}="c()" data-mce-p-src="a.mp4" ) \
                    'src="/favicon.ico" width="300" height="150" /></p>'

      expect(through_the_editor(placeholder))
        .to eq(%(<p><video src="a.mp4" width="300" height="150" #{name}="c()"></video></p>))
    end

    # The document of the editor holds the mark of the editor in the name of a media placeholder.
    it 'stays under the same name with the mark of the editor and the codes of another name' do
      open_editor_as
      through_the_editor('<p><video src="a.mp4" width="300" height="150" @play="p"></video></p>')
      mark = page.evaluate_script(<<~JS)
        /data-mce-p-data-cama-name-([0-9a-z]+)-/.exec(tinymce.get('post_content').getBody().innerHTML)[1]
      JS
      handler = %(<p data-cama-name-#{mark}-#{codes.call('onclick')}="a()">t</p>)
      markup = %(<p data-cama-name-#{mark}-#{codes.call('x><b y')}="1">t</p>)
      long = %(<p data-cama-name-#{mark}#{'-61' * 130_000}="1">t</p>)

      expect(through_the_editor_with_count(handler)).to eq([handler, 0])
      expect(through_the_editor(markup)).to eq(markup)
      # A name of this length stopped the read of the content with a RangeError.
      expect(through_the_editor(long) == long).to be(true)
    end
  end

  # The tree format gives the content as nodes, with no markup text between. A browser ends a CDATA
  # section at its first ">", so the text of this section has no ">".
  it 'returns the names of the author and no mark of the editor in the tree format' do
    open_editor_as
    written = '<div @click="a">t<br class="x" /></div><![CDATA[ <b @x="1" <i @y="2" ]]>'

    tree = page.evaluate_script(<<~JS, written)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return new tinymce.html.Serializer({}, editor.schema).serialize(editor.getContent({ format: 'tree' }));
      })(arguments[0])
    JS

    expect(tree).to eq(written)
  end

  # A plugin adds an attribute filter of the parser or of the serializer by the name of the
  # attribute in the document. The editor of a trusted role gives its parser another name for such
  # an attribute, so the filter of the plugin ran for no element.
  it 'runs an attribute filter that a plugin adds for an attribute name with other characters' do
    open_editor_as

    result = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), seen = [];
        editor.parser.addAttributeFilter('@click', function (nodes, name) {
          for (var i = 0; i < nodes.length; i++) seen.push('parser ' + nodes[i].attr(name));
        });
        editor.serializer.addAttributeFilter(['*ngIf', 'title'], function (nodes, name) {
          for (var i = 0; i < nodes.length; i++) nodes[i].attr(name, nodes[i].attr(name) + '!');
        });
        editor.setContent('<div @click="a" title="t">x</div><p *ngIf="n">y</p>');
        return [seen, editor.getContent().replace(/\\n/g, '')];
      })()
    JS

    expect(result).to eq([['parser a'], '<div @click="a" title="t!">x</div><p *ngif="n!">y</p>'])
  end

  # TinyMCE uses its start tag pattern on the markup with a ">" after it, and reads a start tag with
  # no end as text. The editor of a trusted role used that pattern on the markup alone. The time
  # grew about three times with each word after the tag name.
  it 'reads markup that ends with a start tag with no end in less than a second' do
    open_editor_as
    written = "<p>one</p><div @a#{' b' * 17}"

    time, content = page.evaluate_script(<<~JS, written)
      (function (markup) {
        var editor = tinymce.get('post_content'), start = performance.now();
        editor.setContent(markup);
        return [performance.now() - start, editor.getContent()];
      })(arguments[0])
    JS

    expect(time).to be < 1000
    expect(content.delete("\n")).to eq("<p>one</p><p>&lt;div @a#{' b' * 17}</p>")
  end

  # The pattern of TinyMCE does not match a start tag with a quote in the name of its element.
  it 'does not change a start tag that TinyMCE reads as text' do
    open_editor_as

    expect(through_the_editor('<p>x</p><a"b c @X=1>y').delete("\n")).to eq('<p>x</p><p>&lt;a"b c @X=1&gt;y</p>')
  end

  # The pattern of TinyMCE does not match a start tag such as <a"q" @b>. For each such tag, the
  # editor of a trusted role then searched the rest of the markup for a match.
  it 'reads markup with many start tags that TinyMCE reads as text in a short time' do
    open_editor_as

    time, tags = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), start = performance.now();
        editor.setContent('<p>one</p>' + new Array(40001).join('<a"q" @b>'));
        return [performance.now() - start, editor.getContent().split('@b').length - 1];
      })()
    JS

    expect(time).to be < 10_000
    expect(tags).to eq(40_000)
  end

  # The speed of the machine changes each time, so the example compares two times of one editor. With eight times
  # as many attributes, a save took about 65 times as long. Now it takes about eight times as long.
  it 'writes a tag with thousands of attributes in a time that grows with their number' do
    open_editor_as
    few, many = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        return [2000, 16000].map(function (count) {
          var tag = '<p', times = [];
          for (var a = 0; a < count; a++) tag += ' a' + a + '="1"';
          editor.setContent(tag + '>x</p>');
          for (var run = 0; run < 5; run++) {
            var start = performance.now();
            editor.getContent();
            times.push(performance.now() - start);
          }
          return Math.min.apply(null, times);
        });
      })()
    JS

    expect(many).to be < few * 25
  end

  # A script can give an element an attribute whose name has a capital letter. For an HTML element, getAttribute reads
  # the name in lower case, and finds no such attribute.
  it 'writes an attribute whose name has a capital letter in content with a data-mce-type text' do
    open_editor_as
    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p title="data-mce-type">x</p><p>y</p>');
        editor.getBody().lastChild.setAttributeNS(null, 'dataX', '1');
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS

    expect(content).to eq('<p title="data-mce-type">x</p><p datax="1">y</p>')
  end

  # TinyMCE ends a comment at "-->" and at "--!>". A browser reads "<!-->" as a whole comment with no text,
  # and TinyMCE alone reads it as text. The editor drops that empty comment.
  it 'keeps an attribute name with other characters after a comment that ends with --!>' do
    open_editor_as

    expect(through_the_editor('<!-- c --!><div @x="1">t</div>').delete("\n")).to eq('<!-- c --><div @x="1">t</div>')
    expect(through_the_editor('<!--><p @y="1">t</p>').delete("\n")).to eq('<p @y="1">t</p>')
  end

  # The start tag pattern of TinyMCE can end a quoted value at its first ">". It does so when only
  # one white-space character stands between the value and the end of the tag. It also does so
  # when another character directly follows the value. The editor then cut the value and changed
  # the attribute names of the tag. A browser reads such a tag to its end.
  describe 'a start tag with a ">" in a quoted value' do
    let(:kept) { '<div @click="go()" :class="{ open: n &gt; 0 }">text</div>' }

    it 'keeps its attributes with one white-space character before its end' do
      open_editor_as

      expect(through_the_editor('<div @click="go()" :class="{ open: n > 0 }" >text</div>')).to eq(kept)
      expect(through_the_editor(%(<div\n  @click="go()"\n  :class="{ open: n > 0 }"\n>text</div>))).to eq(kept)
      expect(through_the_editor(%(<p><a href="/x" title='a > b'\t>link</a></p>)))
        .to eq('<p><a href="/x" title="a &gt; b">link</a></p>')
      expect(through_the_editor(kept)).to eq(kept)
    end

    it 'keeps its attributes with another character directly after the value' do
      open_editor_as

      expect(through_the_editor('<div title="a>b"@k="1" id="i">t</div>'))
        .to eq('<div title="a&gt;b" @k="1" id="i">t</div>')
      expect(through_the_editor('<p><img src="/favicon.ico" alt="a>b"/></p>'))
        .to eq('<p><img src="/favicon.ico" alt="a&gt;b" /></p>')
    end

    it 'keeps its attributes in an insert at the caret' do
      open_editor_as

      expect(insert_at_caret('<p>one</p>', '<span @click="i => i" >in</span>'))
        .to eq('<p>one<span @click="i =&gt; i">in</span></p>')
    end

    it 'does not change a tag in the text of a comment' do
      open_editor_as
      written = '<!-- <b @k="a>b" > --><p>t</p>'

      expect(through_the_editor(written).delete("\n")).to eq(written)
    end

    # A browser ends a CDATA section at its first ">". The text after it is markup.
    it 'reads a CDATA section with a tag in its text as a browser reads it' do
      open_editor_as

      expect(through_the_editor('<p>t</p><![CDATA[ <i>x</i> <b title="a>b" > ]]>').delete("\n"))
        .to eq('<p>t</p><!--[CDATA[ <i--><p>x <strong title="a&gt;b"> ]]&gt;</strong></p>')
      expect(through_the_editor('<p>t</p><![CDATA[ <b title="a>b" > ]]').delete("\n"))
        .to eq('<p>t</p><!--[CDATA[ <b title="a--><p>b" &gt; ]]</p>')
    end

    # TinyMCE reads the markup with a ">" after it. So a comment or a CDATA section that lacks only
    # its last ">" is still a comment or a CDATA section. The CDATA section here has no other ">".
    it 'does not change the text of a comment or a CDATA section that lacks only its last ">"' do
      open_editor_as

      expect(through_the_editor('<p>t</p><!-- <b @K="a>b" > --').delete("\n")).to eq('<p>t</p><!-- <b @K="a>b" > -->')
      expect(through_the_editor('<p>t</p><![CDATA[ <b title="a" ]]').delete("\n"))
        .to eq('<p>t</p><![CDATA[ <b title="a" ]]>')
    end

    # A browser ends a doctype and a processing instruction at their first ">". The text after it is markup.
    it 'reads a doctype and a processing instruction with a tag in their text as a browser reads them' do
      open_editor_as_writer('post_content_unfiltered_html')

      expect(through_the_editor('<?x a>b <i title="p>q" > ?><p>t</p>'))
        .to eq("<?x a?>\n<div>b <i title=\"p&gt;q\"> ?&gt;\n<p>t</p>\n</i></div>")
      expect(through_the_editor('<!DOCTYPE a <i title="p>q" >r<p>t</p>')).to eq("<p>q\" &gt;r</p>\n<p>t</p>")
    end

    # U+00A0 is white space for the pattern of TinyMCE, and the start of an attribute name for a
    # browser. With the new name directly after the value, TinyMCE cut the tag.
    it 'keeps its attributes with a character after the value that is white space only for TinyMCE' do
      open_editor_as

      expect(through_the_editor(%(<div title="a>b" class="k">t</div>)))
        .to eq(%(<div title="a&gt;b"  class="k">t</div>))
    end

    # A quote in a name, or in a value with no quotes, can start a value for TinyMCE. TinyMCE then
    # read the tag with another end.
    it 'keeps its attributes with a quote outside a quoted value' do
      open_editor_as

      { '<div a"b title="x>y" >t</div>' => '<div a"b="" title="x&gt;y">t</div>',
        '<div x=a"b @click="n > 0" >t</div>' => '<div x="a&quot;b" @click="n &gt; 0">t</div>',
        '<div title="a>b"x"y >t</div>' => '<div title="a&gt;b" x"y="">t</div>',
        '<div "x" title="a>b" >t</div>' => '<div "x"="" title="a&gt;b">t</div>' }.each do |written, stored|
        expect(through_the_editor(written)).to eq(stored)
        expect(through_the_editor(stored)).to eq(stored)
      end
      expect(through_the_editor('<div a"b title="x>y" >t</div><p title="z">u "v" w</p>').delete("\n"))
        .to eq('<div a"b="" title="x&gt;y">t</div><p title="z">u "v" w</p>')
    end

    # TinyMCE read a quoted value from a quote in a value with no quotes to the next quote, also
    # after the end of the tag.
    it 'reads a tag with a quote in a value with no quotes to its end' do
      open_editor_as

      expect(through_the_editor('<div x=a"b>t</div><p>u "v" w > z</p>').delete("\n"))
        .to eq('<div x="a&quot;b">t</div><p>u "v" w &gt; z</p>')
      expect(through_the_editor('<p>x</p><a c c @X=1"<br>y" text').delete("\n"))
        .to eq('<p>x</p><p><a c="" @x="1&quot;&lt;br">y" text</a></p>')
    end

    # A quote in a name can pair with a quote in a value with no quotes for TinyMCE. The new name
    # of that attribute has no quote, so TinyMCE then read the tag to a later quote.
    it 'reads a tag with a quote in a name and a quote in a value with no quotes to its end' do
      open_editor_as

      expect(through_the_editor(%(<div a'b n=x"y>z" w>text</div>)))
        .to eq(%(<div a'b="" n="x&quot;y">z" w&gt;text</div>))
      expect(through_the_editor('<div q"r a=1"><p>keep</p></div><div q"r a=1">second</div>').delete("\n"))
        .to eq('<div q"r="" a="1&quot;"><p>keep</p></div><div q"r="" a="1&quot;">second</div>')
    end

    # The editor removes a data-mce-type attribute of the content. The tag could then have one
    # white-space character before its end, and a character reference of the removed value went
    # into the tag.
    it 'keeps its attributes when the tag also has a data-mce-type attribute' do
      open_editor_as

      { '<p><span title="a>b" data-mce-type="c">x</span></p>' => '<p><span title="a&gt;b">x</span></p>',
        '<div title="p>q" data-mce-type="a>b" >t</div>' => '<div title="p&gt;q">t</div>',
        %(<div data-mce-type=a'b title='x>y' >t</div>) => '<div title="x&gt;y">t</div>',
        '<div data-mce-type=a"onfocus=alert(1) title="x>y" >t</div>' =>
          '<div title="x&gt;y">t</div>' }.each do |written, stored|
        expect(through_the_editor(written)).to eq(stored)
        expect(through_the_editor(stored)).to eq(stored)
      end
    end

    # A "/" before a removed last data-mce-type attribute stood directly before the end of the tag.
    # TinyMCE then read an element with no content.
    it 'keeps the content of an element with a "/" before a removed data-mce-type attribute' do
      open_editor_as

      expect(through_the_editor('<div class="a"/data-mce-type>T</div>')).to eq('<div class="a">T</div>')
    end

    # The editor writes U+00A0 in a value with no quotes as a character reference. In a removed
    # data-mce-type attribute, the rest of the value after that reference became attributes.
    it 'removes a data-mce-type attribute whose value holds a character that is white space only for TinyMCE' do
      open_editor_as

      expect(through_the_editor("<div data-mce-type=a\u00A0b class=\"c\">z</div>")).to eq('<div class="c">z</div>')
      expect(through_the_editor("<p><img data-mce-type=a\u00A0onerror=x(1) src=\"/favicon.ico\"></p>"))
        .to eq('<p><img src="/favicon.ico" /></p>')
    end

    # A browser ends the name of an element only at a white-space character of HTML. TinyMCE also
    # ended it at U+00A0, and read the rest of the name as attributes with a handler.
    it 'keeps an element whose name holds a character that is white space only for TinyMCE' do
      open_editor_as
      name = "img\u00A0src=x\u00A0onerror=x(1)"
      handlers = "tinymce.get('post_content').getBody().querySelectorAll('[onerror]').length"

      expect(through_the_editor("<p><#{name}>after</p>")).to eq("<p><#{name}>after</#{name}></p>")
      expect(page.evaluate_script(handlers)).to eq(0)
    end

    # TinyMCE gets another name for an element whose name holds U+00A0. The editor tested how TinyMCE reads
    # the tag with the name of the author. An end tag that the editor adds in an svg element had that name too.
    it 'reads the attributes and the end of an element whose name holds U+00A0 as a browser reads them' do
      open_editor_as
      { '<div><em /class="a">x</em ></div>' => '<div><em  class="a">x</em ></div>',
        '<div><span "q @click="go()">x</span "q></div>' =>
          '<div><span "q @click="go()">x</span "q></div>',
        '<p><svg><foo  href="/x"/><g></g></svg></p>' =>
          '<p><svg><foo  href="/x"></foo ><g></g></svg></p>' }.each do |written, stored|
        expect(through_the_editor(written)).to eq(stored)
        expect(through_the_editor(stored)).to eq(stored)
      end
    end

    # TinyMCE puts a br element of its own into an empty format element. A save puts that br element in
    # the place of the element, and then found no parent for the new name of the element.
    it 'saves an element whose name holds U+00A0 and that holds only a br element of TinyMCE' do
      open_editor_as
      stored = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content');
          editor.getBody().innerHTML = '<p>a</p><div><x\\u00A0y><br data-mce-bogus="1"></x\\u00A0y></div>';
          return editor.getContent();
        })()
      JS

      expect(stored).to eq("<p>a</p>\n<div></div>")
    end

    # A browser ends a value with no quotes only at a white-space character of HTML. TinyMCE also
    # ended it at U+00A0 or U+2028, and made an attribute of the rest of the value.
    it 'keeps a value with no quotes that holds a character that is white space only for TinyMCE' do
      open_editor_as

      expect(through_the_editor("<p><a href=/p/a\u00A0b>x</a></p>")).to eq('<p><a href="/p/a&nbsp;b">x</a></p>')
      expect(through_the_editor("<p><span id=a\u00A0b @c=\"1\">x</span></p>"))
        .to eq('<p><span id="a&nbsp;b" @c="1">x</span></p>')
      expect(through_the_editor("<p><span id=a\u2028b>x</span></p>")).to eq("<p><span id=\"a\u2028b\">x</span></p>")
    end

    # TinyMCE read a start tag whose first attribute name starts with a quote as text.
    it 'reads many tags with a quote in a name as a browser reads them, in a short time' do
      open_editor_as

      expect(through_the_editor('<i "q" @b>x</i>')).to eq('<p><i "q"="" @b="">x</i></p>')
      time, tags = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content'), start = performance.now();
          editor.setContent('<p>one</p>' + new Array(5001).join('<i "q" @b>x</i>'));
          return [performance.now() - start, editor.getContent().split('<i "q"="" @b="">x</i>').length - 1];
        })()
      JS

      expect(time).to be < 10_000
      expect(tags).to eq(5000)
    end

    it 'is still cut for a role without post_content_unfiltered_html' do
      open_editor_as_writer

      expect(through_the_editor('<p><a href="/x" title="a > b" >link</a></p>'))
        .to eq('<p><a href="/x" title="&quot;a"> b" &gt;link</a></p>')
    end
  end

  # A browser reads a "/" directly after the name of the element as white space, unless the tag
  # ends there. TinyMCE read such a tag as text.
  it 'reads a start tag with a "/" directly after the name of its element as a browser reads it' do
    open_editor_as

    { '<div/class="k">t</div>' => '<div class="k">t</div>',
      '<div/"a" @b=1>t</div>' => '<div "a"="" @b="1">t</div>',
      '<p><a/href="/x">link</a></p>' => '<p><a href="/x">link</a></p>',
      '<div/class="k" title="a>b" >t</div>' => '<div class="k" title="a&gt;b">t</div>' }.each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # For a role without that permission, a space takes the place of that "/" only where TinyMCE
  # then reads a tag. Text that is no tag stays, and so does the text of a comment.
  it 'reads a "/" directly after an element name as a browser does for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor('<div/class="k">t</div>')).to eq('<div class="k">t</div>')
    expect(through_the_editor('<p>a<br/ >b <span//class="k">c</span></p>'))
      .to eq('<p>a<br />b <span class="k">c</span></p>')
    unchanged = '<p>a<!-- <br/ > -->b &lt;i/c</p>'
    expect(through_the_editor(unchanged)).to eq(unchanged)
    expect(through_the_editor('<p>end <i/c')).to eq('<p>end &lt;i/c</p>')
    # Such a tag with a quote and with no end is text. The pattern for the rest of a tag did not
    # return for it.
    expect(through_the_editor(%(<p>x</p><a/b "c>d" #{'x ' * 22})).delete("\n"))
      .to eq(%(<p>x</p><p>&lt;a/b "c&gt;d" #{'x ' * 21}x</p>))
  end

  # A browser ignores a "/" before the end of the start tag of an element that is not void, and
  # keeps the element open. TinyMCE reads an element with no content there. A save then moved the
  # text out of the element that the page showed it in.
  it 'reads a "/" before the end of a start tag as a browser reads it' do
    open_editor_as

    expect(through_the_editor('<p><i class="fa fa-check" /> Done</p>')).to eq('<p><i class="fa fa-check"> Done</i></p>')
    expect(through_the_editor('<p><i class="x" /> Done</i> more</p>')).to eq('<p><i class="x"> Done</i> more</p>')
    expect(through_the_editor('<div class="a" />text</div>').delete("\n")).to eq('<div class="a">text</div>')
    expect(through_the_editor('<p>a<span class="s"/>b</p><p>c</p>').delete("\n"))
      .to eq('<p>a<span class="s">b</span></p><p>c</p>')
    # The "/" is the end of a value with no quotes.
    expect(through_the_editor('<p><i a=b/>t</i> u</p>')).to eq('<p><i a="b/">t</i> u</p>')
  end

  it 'still ends a void element and an SVG element at a "/" before the end of the start tag' do
    open_editor_as
    void = '<p><br class="a" />x<img src="/favicon.ico" alt="" /></p>'

    expect(through_the_editor(void)).to eq(void)
    expect(through_the_editor('<p><svg><path d="M0" /><circle r="1" /></svg></p>'))
      .to eq('<p><svg><path d="M0"></path><circle r="1"></circle></svg></p>')
  end

  # A part of an svg or math element can hold HTML, such as a foreignObject element. There, a
  # browser ignores that "/" too. A browser also moves a div element out of an svg element.
  it 'keeps an HTML element in an svg or math element open after a "/" before the end of its start tag' do
    open_editor_as

    in_svg = through_the_editor('<p><svg><foreignObject><div class="a" />t</div></foreignObject><path /></svg></p>')
    expect(in_svg.delete("\n"))
      .to eq('<p><svg><foreignobject><div class="a">t</div></foreignobject><path></path></svg></p>')
    expect(through_the_editor('<p><math><mtext><span class="a" />t</span></mtext><mi /></math></p>'))
      .to eq('<p><math><mtext><span class="a">t</span></mtext><mi></mi></math></p>')
    expect(through_the_editor('<div><svg><g><div class="a" />t</div></g></svg></div>').delete("\n"))
      .to eq('<div><svg><g></g></svg><div class="a">t</div></div>')
  end

  # TinyMCE reads the first "/" of the attributes as the end of an element when it is their last
  # character. With a "/" in a value, TinyMCE put the next elements into an SVG element.
  it 'ends an SVG element at the last "/" of its start tag when a value or another place holds a "/"' do
    open_editor_as

    first = '<use xlink:href="/favicon.ico#a"'
    second = '<use xlink:href="/favicon.ico#b"'
    expect(through_the_editor("<p><svg>#{first}/>#{second} /><path/></svg></p>"))
      .to eq("<p><svg>#{first}></use>#{second}></use><path></path></svg></p>")
    expect(through_the_editor('<p><svg><circle a=1 / b=2 /><rect/></svg></p>'))
      .to eq('<p><svg><circle a="1" b="2"></circle><rect></rect></svg></p>')
    # The "/" is the end of a value with no quotes: a browser reads no end of the element.
    expect(through_the_editor('<p><svg><g id=a/><circle r="5"/></g></svg></p>'))
      .to eq('<p><svg><g id="a/"><circle r="5"></circle></g></svg></p>')
  end

  # TinyMCE reads the content of a title or style element as raw text. That text ends at the end tag
  # of that name, or at the end of the markup. In an svg element, a browser ends such an element at
  # that "/".
  it 'ends an SVG element with a raw text name at a "/" before the end of its start tag' do
    open_editor_as

    expect(through_the_editor('<p><svg><title/><path d="M0 0"/></svg> t</p><p>after</p>').delete("\n"))
      .to eq('<p><svg><title></title><path d="M0 0"></path></svg> t</p><p>after</p>')
    expect(through_the_editor('<p><svg><style /><path/></svg></p>').delete("\n"))
      .to eq('<p><svg><style></style><path></path></svg></p>')
    with_text = '<p><svg><title>Icon</title><path d="M0 0"></path></svg></p>'
    expect(through_the_editor(with_text).delete("\n")).to eq(with_text)
  end

  # For such markup, the editor of that role showed no content.
  it 'keeps the content after an SVG title element that ends at a "/" for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor('<p><svg><title/><path d="M0 0"/></svg> t</p><p>after</p>').delete("\n"))
      .to eq('<p>t</p><p>after</p>')
  end

  # For a role without that permission, the editor reads the tags with the token expression of
  # TinyMCE, and gives TinyMCE a space after that "/".
  it 'reads a "/" before the end of a start tag as a browser does for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor('<p><i class="fa fa-check" /> Done</p>')).to eq('<p><i class="fa fa-check"> Done</i></p>')
    expect(through_the_editor('<div class="a" />text</div>').delete("\n")).to eq('<div class="a">text</div>')
    expect(through_the_editor('<p><span/>t</span> u</p>')).to eq('<p><span>t</span> u</p>')
    expect(through_the_editor('<p><i a=b/>t</i> u</p>')).to eq('<p><i a="b/">t</i> u</p>')
    void = '<p><br class="a" />x<img src="/favicon.ico" alt="" /></p>'
    expect(through_the_editor(void)).to eq(void)
  end

  # A browser ends an svg element at an end tag of p or br. It also ends an svg element at a "/"
  # after a quoted value that holds "=". The start tag of the section element is then HTML.
  it 'keeps an element with a "/" in its start tag open after an svg element that another tag ends' do
    open_editor_as_writer

    expect(through_the_editor('<p>x</p><svg></p><section class="c" />text</section>').delete("\n"))
      .to eq('<p>x</p><section class="c">text</section>')
    expect(through_the_editor('<svg viewBox="0 0 1 1" style="x=y"/><section class="c" />Text</section>'))
      .to eq('<section class="c">Text</section>')
  end

  # The other parts of an svg or math element that hold HTML, and a font element that leaves an svg
  # element.
  it 'reads a "/" in a start tag as a browser does in each part of an svg or math element that holds HTML' do
    open_editor_as

    { '<p><math><annotation-xml encoding="text/html"><div class="a" />t</div></annotation-xml></math></p>' =>
        '<p><math><annotation-xml encoding="text/html"><div class="a">t</div></annotation-xml></math></p>',
      '<p><math><annotation-xml><mi class="a" />t</annotation-xml></math></p>' =>
        '<p><math><annotation-xml><mi class="a"></mi>t</annotation-xml></math></p>',
      %(<p><math><annotation-xml d=' encoding="text/html"'><mi class="a" />t</annotation-xml></math></p>) =>
        '<p><math><annotation-xml d=" encoding=&quot;text/html&quot;"><mi class="a"></mi>t</annotation-xml></math></p>',
      '<p><svg><desc><span class="a" />t</span></desc></svg></p>' =>
        '<p><svg><desc><span class="a">t</span></desc></svg></p>',
      '<p><math><mtext><mglyph class="a" />t<span class="b" />u</span></mtext></math></p>' =>
        '<p><math><mtext><mglyph class="a"></mglyph>t<span class="b">u</span></mtext></math></p>',
      '<p><svg><font color="red" />t</font><g /></svg></p>' =>
        '<p><svg></svg><span style="color: red;">t</span><g></g></p>' }.each do |written, stored|
      expect(through_the_editor(written).delete("\n")).to eq(stored)
    end
  end

  # Each such tag keeps its element open. So thousands of them made thousands of nested elements,
  # and TinyMCE stopped with an error. Chrome keeps 512 open elements at most.
  it 'reads 6,000 start tags with a "/" before their end with no error' do
    open_editor_as
    count = <<~JS
      (function (markup, part) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return editor.getContent().split(part).length - 1;
      })(arguments[0], arguments[1])
    JS

    expect(page.evaluate_script(count, "<p>#{'<i class="fa fa-check" /> x ' * 6000}</p>", '<i class="fa fa-check">'))
      .to eq(6000)
    # Past that limit, a browser puts each later element into the element at the limit, with its text.
    # So the editor stores no i element with no content.
    expect(page.evaluate_script(count, "<p>#{'<i class="fa" /> x ' * 6000}</p>",
                                '<i class="fa"></i>')).to eq(0)
    # The limit counts the open elements, and not the tags of the content.
    expect(page.evaluate_script(count, '<p><i class="fa" /> A</p>' * 700, '<i class="fa"> A</i>')).to eq(700)
  end

  it 'reads 6,000 start tags with a "/" before their end for a role without post_content_unfiltered_html' do
    open_editor_as_writer
    counts = <<~JS
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        var content = editor.getContent();
        return [content.split('<i class="fa">').length - 1, content.split('<i class="fa"></i>').length - 1];
      })(arguments[0])
    JS

    # The p element and 511 i elements are open at the limit. Each later tag ends its element.
    expect(page.evaluate_script(counts, "<p>#{'<i class="fa" /> x ' * 6000}</p>")).to eq([6000, 6000 - 511])
  end

  # A second p start tag ends the open p element, so 600 of them keep one element open. The count
  # for the limit kept each of them, and the text then left the i element.
  it 'counts no element that the next start tag ended for the limit of open elements' do
    open_editor_as

    expect(through_the_editor("<div>#{'<p>x' * 600}<i class=\"fa\" />Done</i></div>").delete("\n"))
      .to eq("<div>#{'<p>x</p>' * 599}<p>x<i class=\"fa\">Done</i></p></div>")
  end

  it 'counts no element that the next start tag ended for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(through_the_editor("<div>#{'<p>x' * 600}<i class=\"fa\" />Done</i></div>").delete("\n"))
      .to eq("<div>#{'<p>x</p>' * 599}<p>x<i class=\"fa\">Done</i></p></div>")
  end

  # TinyMCE removes an element of some kinds when it has no content, such as strong, sub or table.
  # The editor of a trusted role keeps such an element when it has an attribute.
  it 'keeps an element with no content that has an attribute' do
    open_editor_as
    content = '<p>x<strong onclick="a()"></strong><b class="caret"></b><sub data-x="1"></sub>y</p>' \
              '<table class="t"></table><blockquote class="q"></blockquote>'

    expect(through_the_editor(content)).to include(
      '<strong onclick="a()"></strong>', '<strong class="caret"></strong>', '<sub data-x="1"></sub>',
      '<table class="t"></table>', '<blockquote class="q"></blockquote>'
    )
  end

  # TinyMCE and its plugins add attributes with a name that starts with data-mce- for their own
  # use. A plugin can test with such an attribute if the editor removes an element.
  it 'removes an element with no content that has only an attribute of TinyMCE' do
    open_editor_as

    content = through_the_editor('<p>x<em data-mce-kept="1"></em><strong class="k" data-mce-kept="1"></strong>y</p>')

    expect(content).to eq('<p>x<strong class="k" data-mce-kept="1"></strong>y</p>')
  end

  # An attribute is content only when the editor writes it at a save. TinyMCE gives a table in its
  # document a class of its own, and writes no href attribute with no value. It keeps a tabindex
  # attribute under a data-mce- name in its document, and writes it at a save.
  it 'reads an attribute as content only when a save writes it' do
    open_editor_as
    focus = '<p>a<strong tabindex="0"></strong>b</p>'

    expect(through_the_editor('<p>a</p><table><p>x</p></table>').delete("\n")).to eq('<p>a</p><p>x</p>')
    expect(through_the_editor('<p>a<sub style=""></sub>b</p>')).to eq('<p>ab</p>')
    expect(through_the_editor(focus)).to eq(focus)
    expect(insert_at_caret('<p>written</p>', '<p>t</p><p><strong tabindex="0"></strong></p>'))
      .to eq('<p>written</p><p>t</p><p><strong tabindex="0"></strong></p>')
  end

  it 'still removes an element with no content and no attribute' do
    open_editor_as

    expect(through_the_editor('<p>x<strong></strong><sub></sub>y</p><table></table>')).to eq('<p>xy</p>')
  end

  # TinyMCE fills a block of some kinds that has no content with a space, such as td or h2, and
  # removes what the block holds. For a trusted role, an element with an attribute is content.
  it 'keeps an element with no content that has an attribute in a block that TinyMCE fills' do
    open_editor_as
    content = '<table><tbody><tr><td><strong class="k"></strong></td><th><i class="fa fa-check"></i></th></tr>' \
              '</tbody></table><h2><em id="anchor"></em></h2>'

    expect(through_the_editor(content).delete("\n")).to eq(content)
    expect(through_the_editor('<h2><em></em></h2>')).to eq('<h2>&nbsp;</h2>')
  end

  # TinyMCE removes an element that holds a block where its rules permit none, with the attributes
  # of the element. It splits an inline element around a block, and each part gets the attributes.
  # TinyMCE moves a block out of a p element, and removes a part of that element that has no
  # content. Such a part lost an element with an attribute and no content.
  # - In content, a browser moves the block out first. The end tag of the p element then makes an empty
  #   paragraph, and a save writes it as a br element.
  it 'keeps an element with an attribute and no content when TinyMCE splits a p element' do
    open_editor_as

    expect(through_the_editor('<p>text<div>a</div><div class="clearfix"></div></p>').delete("\n"))
      .to eq('<p>text</p><div>a</div><div class="clearfix"></div><br />')
    expect(through_the_editor('<p>text<div>a</div><span class="s"></span></p>').delete("\n"))
      .to eq('<p>text</p><div>a</div><p><span class="s"></span></p><br />')
    expect(insert_at_caret('<p>written</p>', '<p>x</p><div class="clearfix"></div>'))
      .to eq('<p>written</p><p>x</p><div class="clearfix"></div>')
  end

  # TinyMCE removes a part of a split p element that holds only a br element. It tests that part
  # by the name of its one child, so a br element with an attribute went too.
  it 'keeps a br element with an attribute when TinyMCE splits a p element' do
    open_editor_as
    floated = '<p>intro<div style="float:left">a</div><br style="clear:both"></p><p>next</p>'

    expect(through_the_editor('<p>text<div>a</div><br class="x"></p>').delete("\n"))
      .to eq('<p>text</p><div>a</div><p><br class="x" /></p><br />')
    expect(through_the_editor(floated).delete("\n"))
      .to eq('<p>intro</p><div style="float: left;">a</div><p><br style="clear: both;" /></p><br /><p>next</p>')
    # A br element with no attribute goes in an insert, as in each other editor.
    expect(insert_at_caret('<p>written</p>', '<p>t<div>a</div><br></p>')).to eq('<p>written</p><p>t</p><div>a</div>')
    # In content, a browser ends the p element at the block first. So the br element stays as a line, and
    # the end tag of the p element makes an empty paragraph.
    expect(through_the_editor('<p>t<div>a</div><br></p>').delete("\n")).to eq('<p>t</p><div>a</div><br /><br />')
  end

  it 'keeps a br element with an attribute after a block in a pasted p element' do
    open_editor_as

    pasted = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: '<p>t<div>a</div><br class="x"></p>' });
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS

    # A browser ends the p element before the block. The end tag of the p element then makes an empty
    # paragraph, which a save writes as a br element.
    expect(pasted).to eq('<p>one</p><p>t</p><div>a</div><p><br class="x" /></p><br />')
  end

  it 'keeps a br element with an attribute after a block in a p element for another role too' do
    open_editor_as_writer

    expect(through_the_editor('<p>text<div>a</div><br class="x"></p>').delete("\n"))
      .to eq('<p>text</p><div>a</div><p><br class="x" /></p>')
  end

  it 'still removes an element with an attribute and no content at the split of a p element for another role' do
    open_editor_as_writer

    expect(through_the_editor('<p>text<div>a</div><div class="clearfix"></div></p>').delete("\n"))
      .to eq('<p>text</p><div>a</div>')
  end

  # A browser ends an open heading at a heading end tag of each level. TinyMCE kept the heading
  # open, and the second set of child rules then kept each later block in it.
  it 'ends a heading at a heading end tag of another level, as a browser does' do
    open_editor_as

    expect(through_the_editor('<h3>Title</h4><p>text</p><p>more</p>').delete("\n"))
      .to eq('<h3>Title</h3><p>text</p><p>more</p>')
    expect(through_the_editor('<div><h3>Title</h2><p>text</p></div><p>after</p>').delete("\n"))
      .to eq('<div><h3>Title</h3><p>text</p></div><p>after</p>')
    expect(through_the_editor('<h2><div>x</div></h2>').delete("\n")).to eq('<h2><div>x</div></h2>')
    # A browser ignores such an end tag in a table cell of a table in the heading.
    expect(through_the_editor('<div><h2><table><tr><td>x</h3>y</td></tr></table></h2>z</div>').delete("\n"))
      .to eq('<div><h2><table><tbody><tr><td>xy</td></tr></tbody></table></h2>z</div>')
    # The text after such an end tag is outside the heading. TinyMCE kept that text in the heading.
    expect(through_the_editor('<h2>x</h5>y<div>z</div>').delete("\n")).to eq('<h2>x</h2><p>y</p><div>z</div>')
  end

  it 'keeps an element that holds a block where the rules of TinyMCE permit none' do
    open_editor_as

    ['<a href="/x" class="card" onclick="c()"><div class="body">text</div></a>',
     '<a href="/x"><h2>Title</h2><p>t</p></a>', '<p>a</p><span class="s"><div>block</div></span>',
     '<ul class="u"><p>x</p></ul>', '<ol class="o"><div>x</div></ol>', '<h2 class="t"><div>x</div></h2>',
     '<strong class="x"><p>text</p></strong>', '<label class="l"><div>x</div></label>',
     '<select class="s"><option value="1"><div class="d">x</div></option></select>',
     '<p><select class="s"><option><div>x</div></option></select></p>',
     '<em onclick="a()">a<h3>b</h3>c</em>', '<a href="/1"><div>one</div></a><a href="/2"><div>two</div></a>',
     '<div class="row"><a href="/x" class="card"><div>in a block</div></a></div>'].each do |content|
      expect(through_the_editor(content).delete("\n")).to eq(content)
    end
  end

  # The serializer of TinyMCE writes a line feed before and after a block. A pre and a code element
  # keep each line feed, so each save added lines to such an element that holds a block.
  it 'adds no line feed to a pre or code element that holds a block, also after a third save' do
    open_editor_as

    ['<pre><div>a</div><div>b</div></pre>', '<code><div>a</div><div>b</div></code>',
     "<pre>x<div>a</div>\ny</pre>", '<pre><ul><li>a</li><li>b</li></ul></pre>',
     '<pre><script>var a;</script><style>b{}</style><h2>t</h2></pre>'].each do |content|
      stored = content
      3.times { stored = through_the_editor(stored) }

      expect(stored).to eq(content)
    end
    # A browser splits an a element in a p element at its block.
    expect(through_the_editor('<pre><p><a href="/x"><div>k</div></a></p></pre>'))
      .to eq('<pre><p><a href="/x"></a></p><div><a href="/x">k</a></div><br /></pre>')
    # A block outside such an element gets its line feeds, as before.
    expect(through_the_editor('<div><div>a</div></div><pre>x</pre>')).to eq("<div>\n<div>a</div>\n</div>\n<pre>x</pre>")
  end

  # In an svg element, the serializer wrote a line feed before and after a title or style element. A
  # second save made a space of the first one.
  it 'adds no white space in an svg or math element, also after a third save' do
    open_editor_as

    ['<p><svg><title>Icon</title><path d="M0 0"></path></svg> t</p>',
     '<p><svg><style>b{}</style><g><title>a</title></g></svg></p>',
     '<p><svg><foreignobject><div>a</div><div>b</div></foreignobject></svg></p>',
     '<p><math><mtext>a</mtext><mi>x</mi></math></p>'].each do |content|
      stored = content
      3.times { stored = through_the_editor(stored) }

      expect(stored).to eq(content)
    end
  end

  # The parser of TinyMCE removes the white space directly before a block. A pre and a code element
  # show each space and each line feed.
  it 'keeps the white space before a block in a pre or code element, also after a second save' do
    open_editor_as

    ["<pre>a\n\n<div>b</div></pre>", "<pre><div>a</div>\n<div>b</div></pre>", '<pre>  <div>a</div></pre>',
     "<pre><code><div class=\"line\">a</div>\n<div class=\"line\">b</div></code></pre>",
     "<pre><ul>\n<li>a</li>\n<li>b</li>\n</ul></pre>"].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
    # The helper removes each line feed from its result, so this text has spaces.
    expect(insert_at_caret('<p>written</p>', '<pre>a  <div>b</div></pre>'))
      .to eq('<p>written</p><pre>a  <div>b</div></pre>')
  end

  it 'keeps the white space before a block in a pre or code element in a paste' do
    open_editor_as

    pasted = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: '<pre>a\\n\\n<div>b</div>\\n<div>c</div></pre>' });
        return editor.getContent();
      })()
    JS

    expect(pasted).to include("<pre>a\n\n<div>b</div>\n<div>c</div></pre>")
    expect(pasted).not_to include('cama-space')
  end

  # The editor counts the pre and code tags in the text, and TinyMCE can read broken markup in
  # another way. The tree of TinyMCE then decides where the white space stays.
  it 'leaves no mark of its own in broken markup, and removes the white space outside a pre element' do
    open_editor_as

    { "<pre>a\n<div>b</div><p>after</p>\n<p>more</p>" => "<pre>a\n<div>b</div><p>after</p>\n<p>more</p></pre>",
      "<pre/>t\n<div>b</div>" => "<pre>t\n<div>b</div></pre>",
      "</pre><div>a</div>\n<div>b</div>" => "<div>a</div>\n<div>b</div>",
      "<pre title=\"x\n<div>\">a\n<div>b</div></pre>" =>
        "<pre title=\"x\n&lt;div&gt;\">a\n<div>b</div></pre>" }.each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
    end
  end

  # An insert of TinyMCE can leave an empty text node in the document of the editor.
  it 'keeps the white space before a block in a pre element when an empty text node follows it' do
    open_editor_as
    stored = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), doc = editor.getDoc(), pre = doc.createElement('pre');
        var block = doc.createElement('div');
        block.textContent = 'x';
        pre.appendChild(doc.createTextNode('a '));
        pre.appendChild(doc.createTextNode(''));
        pre.appendChild(block);
        editor.getBody().innerHTML = '';
        editor.getBody().appendChild(pre);
        return editor.getContent();
      })()
    JS

    expect(stored).to eq('<pre>a <div>x</div></pre>')
  end

  it 'still removes the white space before a block in a pre element for a role that is not trusted' do
    open_editor_as_writer

    expect(through_the_editor("<pre>a\n\n<span>b</span>\n<div>c</div></pre>"))
      .to eq("<pre>a\n\n<span>b</span></pre>\n<div>c</div>")
  end

  # The parser of TinyMCE has one state for the white space of a pre element. The end tag of a code
  # element in that pre element set the state off. The rest of the pre element then lost its line
  # feeds and its indents, and the pre element lost the indent of its first line.
  it 'keeps the white space of a pre element that holds a code element, also after a second save' do
    open_editor_as

    ["<pre>  a\n<code>b</code>\nc\n  d\n</pre>", "<pre><code>a\n  b</code>\n<code>c\n  d</code>\n</pre>",
     "<pre>a\n<span><code>b</code> c\n  d</span>\n  e</pre>", "<pre>a\t<code>b</code>\t\tc</pre>",
     "<pre>a\n<pre>b</pre>\n  c\n<div>k</div>\n  z</pre>", "<pre>a <script>var x;</script>\n  b</pre>",
     "<pre><code>a</code>\n<div>  b  </div>\n</pre>", "<pre>\n\n  a<code>b</code>\n c</pre>"].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
  end

  # The copy for the serializer found a white-space element with a call that does not read the
  # content of a template element. A parent of a node in that content is a document fragment.
  it 'keeps the white space after a code element, and before a block, in a template element' do
    open_editor_as
    in_template = "<pre><code>a</code>\n  b\n    c</pre>"
    blocks = "<pre>x<template><div>a</div>\n<div>b</div></template></pre>"
    stored = through_the_editor("<template>#{in_template}</template><p>text</p>")

    expect(stored).to include(in_template)
    expect(through_the_editor(stored)).to eq(stored)
    expect(through_the_editor(blocks)).to eq(blocks)
  end

  it 'keeps the white space of a pre element that holds a code element in an insert and in a paste' do
    open_editor_as
    block = "<pre>  a\n<code>b</code>\nc\n  d\n</pre>"

    # The helper removes each line feed from its result, so this text has spaces.
    expect(insert_at_caret('<p>written</p>', '<pre>  a <code>b</code>  c   d</pre>'))
      .to eq('<p>written</p><pre>  a <code>b</code>  c   d</pre>')

    pasted = page.evaluate_script(<<~JS, block)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: markup });
        return editor.getContent();
      })(arguments[0])
    JS

    expect(pasted).to include(block)
    expect(pasted).not_to include('cama-ws')
  end

  # The editor counts the tags in the text, and TinyMCE can read broken markup in another way. The
  # editor then parses the markup again with the rules of TinyMCE.
  it 'leaves no text of its own in the place of white space in broken markup' do
    open_editor_as

    { "<pre/>t <code>x</code>\n  y\n<div>b</div>" => "<pre>t <code>x</code>\n  y\n<div>b</div></pre>",
      "</pre>a <code>b</code>\n c" => '<p>a <code>b</code> c</p>',
      "<pre>a <code>b</code>\n c" => "<pre>a <code>b</code>\n c</pre>" }.each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
    end
  end

  # The editor of another role has a rule of its own for that white space.
  it 'keeps the white space of a pre element with a code element for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    ["<pre>  a\n<code>b</code>\nc\n  d\n</pre>", "<pre>x<code>k</code>\n  y\n\tz\n</pre>",
     "<pre>\n\n<code>k</code>\n y</pre>", "<div>\n<pre>a\n<code>b</code>\n c</pre>\ntext more</div>"].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
    # TinyMCE reads this markup in another way than the count of its tags, so its rule stays.
    expect(through_the_editor("<pre><code>a\n b</pre><p>t  \n x</p>"))
      .to eq("<pre><code>a\n b</code></pre>\n<p>t x</p>")
    # A filter of the parser reads a text of the editor in the place of each group of white space.
    seen = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), texts = [];
        editor.parser.addNodeFilter('pre', function (nodes) { texts.push(nodes[0].lastChild.value); });
        editor.setContent('<pre>x<code>k</code>\\n  y</pre>');
        return [texts[0], editor.getContent()];
      })()
    JS
    expect(seen.first).to match(/\A_cama-in-[0-9a-z]+-nss_y\z/)
    expect(seen.last).to eq("<pre>x<code>k</code>\n  y</pre>")
  end

  # The serialize function of that role writes texts and wbr elements of its own in its copy of the
  # document. A result in the tree format holds none of them.
  it 'returns a tree with no mark of the editor for a role without post_content_unfiltered_html' do
    open_editor_as_writer
    written = %(<pre>a\n  b<code>c</code>\n  d</pre><p>x<br class="k" /></p>)

    tree = page.evaluate_script(<<~JS, written)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return new tinymce.html.Serializer({}, editor.schema).serialize(editor.getContent({ format: 'tree' }));
      })(arguments[0])
    JS

    expect(tree).to eq(written)
  end

  # For TinyMCE, an end tag with no open element of its name ends nothing. A code element with no end
  # tag ends with its pre element. The counts of the open elements followed neither rule.
  it 'keeps the lines of a pre element beside an end tag with no open element' do
    open_editor_as

    expect(through_the_editor("<pre><code>a</code></code>\n  b\n    c</pre>"))
      .to eq("<pre><code>a</code>\n  b\n    c</pre>")
    # A browser opens the code element with no end tag again in the next pre element.
    expect(through_the_editor("<pre><code>a\n  b</pre><pre><code>x</code>\n   y</pre>"))
      .to eq("<pre><code>a\n  b</code></pre>\n<pre><code><code>x</code>\n   y</code></pre>")
  end

  it 'keeps the lines of a pre element beside a stray end tag for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(through_the_editor("<pre><code>a</code></code>\n  b\n    c</pre>"))
      .to eq("<pre><code>a</code>\n  b\n    c</pre>")
    expect(through_the_editor("<pre><code>a\n  b</pre><pre><code>x</code>\n   y</pre>"))
      .to eq("<pre><code>a\n  b</code></pre>\n<pre><code>x</code>\n   y</pre>")
  end

  # A character reference can give a white-space character. The parser of TinyMCE reads it as that
  # character, and made one space of it after a code element in a pre element.
  it 'keeps white space that a character reference gives after a code element in a pre element' do
    open_editor_as

    expect(through_the_editor('<pre><code>x</code>&#10;  y</pre>')).to eq("<pre><code>x</code>\n  y</pre>")
    expect(through_the_editor('<pre><code>x</code>&#9;y&Tab;z&NewLine;w</pre>'))
      .to eq("<pre><code>x</code>\ty\tz\nw</pre>")
    # A numeric reference with no ";" took the first letters of the text of the editor.
    expect(through_the_editor('<pre><code>x</code>&#x0A y</pre>')).to eq("<pre><code>x</code>\n y</pre>")
  end

  it 'keeps white space that a character reference gives for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(through_the_editor('<pre><code>x</code>&#10;  y</pre>')).to eq("<pre><code>x</code>\n  y</pre>")
    expect(through_the_editor('<pre><code>x</code>&#10 y</pre>')).to eq("<pre><code>x</code>\n y</pre>")
  end

  # TinyMCE reads each letter and digit after "&#" as the number of a reference. So it read the start of the
  # text that takes the place of white space, and a save stored the rest of that text.
  it 'stores no part of its own text after a character reference with no ";"' do
    open_editor_as

    { '&#65' => 'A', '&#x41' => 'A', '&#' => '&amp;#', '&#x' => '&amp;#x' }.each do |written, stored|
      expect(through_the_editor("<pre><code>x</code>#{written}  y</pre>"))
        .to eq("<pre><code>x</code>#{stored}  y</pre>")
    end
  end

  it 'stores no part of its own text after a character reference with no ";" for another role' do
    open_editor_as_writer

    { '&#65' => 'A', '&#x41' => 'A', '&#' => '&amp;#', '&#x' => '&amp;#x' }.each do |written, stored|
      expect(through_the_editor("<pre><code>x</code>#{written}  y</pre>"))
        .to eq("<pre><code>x</code>#{stored}  y</pre>")
      expect(through_the_editor("<p>a #{written} <style>x</style> b</p>")).to eq("<p>a #{stored} b</p>")
    end
  end

  # A text of the editor takes the place of white space. When that text started with "-", it made the start
  # of a comment with a "<!-" before it. The markup up to the next "-->" was then a comment.
  it 'stores the text "<!-" before white space as text' do
    open_editor_as

    expect(through_the_editor("<pre><code>a</code>\n<!- note -->\nb</pre>"))
      .to eq("<pre><code>a</code>\n&lt;!- note --&gt;\nb</pre>")
  end

  it 'stores the text "<!-" before white space as text for another role' do
    open_editor_as_writer

    expect(through_the_editor("<pre><code>a</code>\n<!- note -->\nb</pre>"))
      .to eq("<pre><code>a</code>\n&lt;!- note --&gt;\nb</pre>")
    expect(through_the_editor('<p>a <!- <style>x</style> b</p><p>c --></p>'))
      .to eq("<p>a &lt;!- b</p>\n<p>c --&gt;</p>")
  end

  # TinyMCE ignores an end tag with no open element of its name. So white space before such a tag
  # is directly before the block after it, where the parser removes it.
  it 'keeps the white space before a stray end tag and a block in a pre element' do
    open_editor_as

    expect(through_the_editor("<pre>q\n</b><div>a</div></pre>")).to eq("<pre>q\n<div>a</div></pre>")
  end

  # What a plugin reads while the editor writes its content. The result holds the markup of the
  # PreProcess event and the content of the PostProcess event. It also holds the wbr elements that a
  # serializer filter gets.
  def marks_that_a_plugin_reads
    page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), seen = { filter: 0 };
        editor.on('PreProcess', function (e) { seen.pre = e.node.innerHTML; });
        editor.on('PostProcess', function (e) { seen.post = e.content; });
        editor.serializer.addNodeFilter('wbr', function (nodes) { seen.filter += nodes.length; });
        editor.setContent('<div>t<br style="clear: both;" /></div><pre>\\n\\nx</pre><pre>a\\n  b<code>c</code>\\n  d</pre>');
        seen.content = editor.getContent();
        seen.raw = editor.getContent({ format: 'raw' });
        return seen;
      })()
    JS
  end

  # The documents for a plugin developer name the readers of each mark. The data-cama-lf attribute
  # is in the document, so the PreProcess event and the raw format hold it.
  it 'gives its marks to a PreProcess listener, a PostProcess listener and a serializer filter' do
    open_editor_as
    seen = marks_that_a_plugin_reads

    expect(seen['pre']).to include('data-cama-br=', 'cama-ws-', 'data-cama-lf=')
    expect(seen['post']).to include('data-cama-br=', 'cama-ws-')
    expect(seen['post']).not_to include('data-cama-lf=')
    expect(seen['filter']).to be >= 1
    expect(seen['raw']).to include('data-cama-lf=')
    stored = %(<div>t<br style="clear: both;" /></div>\n<pre>\n\nx</pre>\n<pre>a\n  b<code>c</code>\n  d</pre>)
    expect(seen['content']).to eq(stored)
  end

  it 'gives its marks to listeners and serializer filters for a role without post_content_unfiltered_html' do
    open_editor_as_writer
    seen = marks_that_a_plugin_reads

    expect(seen['pre']).to include('data-cama-br=', 'cama-in-', 'data-cama-lf=')
    expect(seen['post']).to include('data-cama-br=', 'cama-in-')
    expect(seen['filter']).to be >= 1
    stored = %(<div>t<br style="clear: both;" /></div>\n<pre>\n\nx</pre>\n<pre>a\n  b<code>c</code>\n  d</pre>)
    expect(seen['content']).to eq(stored)
  end

  # TinyMCE gives a table element and an a element with no href value a class of its own in its
  # document, or removes that class. An empty class attribute of such an element then went.
  it 'keeps an empty class attribute on a table element and on an a element with no href value' do
    open_editor_as

    ['<table class=""><tbody><tr><td>c</td></tr></tbody></table>',
     '<table class="" border="1"><tbody><tr><td>c</td></tr></tbody></table>',
     '<p><a id="i" class="" title="t">x</a></p>', '<p><a class="" name="n">x</a></p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored.delete("\n")).to eq(content)
      expect(through_the_editor(stored).delete("\n")).to eq(content)
    end
    with_class = '<table class="k"><tbody><tr><td>c</td></tr></tbody></table>'
    expect(through_the_editor(with_class).delete("\n")).to eq(with_class)
  end

  it 'keeps an empty class attribute on a table or an a element for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    ['<table class=""><tbody><tr><td>c</td></tr></tbody></table>',
     '<p><a class="" name="n"></a>x</p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored.delete("\n")).to eq(content)
      expect(through_the_editor(stored).delete("\n")).to eq(content)
    end
  end

  # TinyMCE moves the content out of an a element that has an id or a name attribute and no href
  # value. The editor of a trusted role keeps the content in that element.
  it 'keeps the content of an a element that has an id or a name attribute and no href value' do
    open_editor_as

    ['<p><a id="open" class="btn" onclick="go()">Open</a></p>', '<p><a name="top">Top</a> text</p>',
     '<a id="x" class="anchor"><h2>Heading</h2></a>', '<p><a id="e"></a>empty</p>'].each do |content|
      expect(through_the_editor(content).delete("\n")).to eq(content)
    end
    expect(insert_at_caret('<p>written</p>', '<a id="i" class="k">ins <b>b</b></a>'))
      .to eq('<p>written<a id="i" class="k">ins <strong>b</strong></a></p>')
  end

  # In its document, TinyMCE shows a named anchor with no href value as a small box, which the
  # author cannot edit. A named anchor is an a element with an id or a name attribute.
  it 'shows an a element with an id attribute as a box only when it has no content' do
    open_editor_as

    classes = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p><a id="open">Open</a> <a id="e"></a></p>');
        return [].map.call(editor.getBody().querySelectorAll('a'), function (a) { return a.className; });
      })()
    JS

    expect(classes).to eq(['', 'mce-item-anchor'])
  end

  # The paste plugin of TinyMCE parses a paste with a parser of its own, which has that rule. So
  # that parser gets another name for the id and name attributes of such an element.
  it 'keeps the content of an a element with an id attribute in a paste' do
    open_editor_as

    result = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), seen = [];
        editor.on('PastePostProcess', function (e) { seen.push(e.node.innerHTML); });
        editor.setContent('<p>one</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false,
                           { content: '<p><a id="p1" name="n1" class="c">pasted <b>text</b></a></p>' });
        return [editor.getContent().replace(/\\n/g, ''), seen.join('')];
      })()
    JS

    expect(result.first).to eq('<p>one</p><p><a id="p1" name="n1" class="c">pasted <strong>text</strong></a></p>')
    expect(result.last).to match(/<a data-cama-name-\w+-69-64="p1" data-cama-name-\w+-6e-61-6d-65="n1" class="c">/)
  end

  it 'still empties an a element with an id attribute on a page that gives allow_html_in_named_anchor: false' do
    open_editor_as
    page.execute_script(<<~JS)
      $('<textarea id="anchor_editor"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '#anchor_editor', allow_html_in_named_anchor: false }));
    JS
    wait_for_editor('anchor_editor')

    expect(through_the_editor('<p><a id="open">Open</a></p>', editor: 'anchor_editor'))
      .to eq('<p><a id="open"></a>Open</p>')
  end

  # Creates a second editor with the settings that a page gives.
  def editor_of_a_page(id, settings_js)
    page.execute_script(<<~JS)
      $('<textarea id="#{id}"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '##{id}', #{settings_js} }));
    JS
    wait_for_editor(id)
  end

  # With that setting, TinyMCE puts no p element around a text at the top level. The editor put one around
  # a script element in such a text, and a save then removed the white space beside the script element.
  it 'keeps the white space beside a top-level script element on a page with no forced_root_block' do
    open_editor_as
    editor_of_a_page('no_root_editor', 'forced_root_block: false')
    content = 'Hello <strong>w</strong> <script>x()</script> world'
    stored = page.evaluate_script(<<~JS, content)
      (function (markup) {
        var editor = tinymce.get('no_root_editor');
        editor.setContent(markup);
        editor.nodeChanged();
        return editor.getContent();
      })(arguments[0])
    JS

    expect(stored).to eq(content)
  end

  # A page can give element settings of TinyMCE. The schema of a trusted editor permits each
  # element, so those settings remove none.
  it 'keeps an element that a page excludes with valid_elements, invalid_elements and valid_children' do
    open_editor_as
    editor_of_a_page('settings_editor',
                     "invalid_elements: 'em', valid_elements: 'p,strong', valid_children: '-p[strong]'")
    content = '<p>a <em>b</em> <strong>c</strong></p>'

    expect(through_the_editor(content, editor: 'settings_editor')).to eq(content)
  end

  it 'still applies the element settings of a page for a role without post_content_unfiltered_html' do
    open_editor_as_writer
    editor_of_a_page('settings_editor',
                     "invalid_elements: 'em', valid_elements: 'p,strong', valid_children: '-p[strong]'")

    expect(through_the_editor('<p>a <em>b</em> <strong>c</strong></p>', editor: 'settings_editor').delete("\n"))
      .to eq('<p>a b</p><p><strong>c</strong></p>')
  end

  # A rule of TinyMCE with a required attribute, or for an element with no attribute, is no rule
  # for the name of an element alone. TinyMCE gives the span element such a rule.
  it 'still applies a rule of a page that needs an attribute, and the span rule of TinyMCE' do
    open_editor_as
    editor_of_a_page('rule_editor', "invalid_elements: 'span', valid_elements: 'img[!src|alt],strong![class],p'")

    images = '<p><img alt="x" onerror="z()"> <img src="/favicon.ico" alt="y"></p>'
    expect(through_the_editor(images, editor: 'rule_editor')).to eq('<p><img src="/favicon.ico" alt="y" /></p>')
    expect(through_the_editor('<p><strong>a</strong> <strong class="k">b</strong></p>', editor: 'rule_editor'))
      .to eq('<p>a <strong class="k">b</strong></p>')
    expect(through_the_editor('<p>a <span class="s">b</span> c</p>', editor: 'rule_editor')).to eq('<p>a b c</p>')
  end

  it 'still empties an a element with an id attribute for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(through_the_editor('<p><a id="open">Open</a></p>')).to eq('<p><a id="open"></a>Open</p>')
  end

  # TinyMCE gives its own elements a data-mce-type attribute, and its parser searches the text of
  # each start tag for that name. When it finds the text, also in a value, it removes each URL
  # attribute and each on* attribute of the element.
  it 'keeps each attribute of an element whose start tag holds the text data-mce-type' do
    open_editor_as

    ['<p><a href="/x" title="the data-mce-type attribute" onclick="go()">link</a></p>',
     '<p><img src="/favicon.ico" alt="data-mce-type" onerror="a()" /></p>',
     '<div data-mce-typeahead="1" onclick="x()">y</div>',
     '<p><a href="/x" @data-mce-type.x="1" onclick="go()">link</a></p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
    expect(insert_at_caret('<p>written</p>', '<a href="/i" title="data-mce-type" onclick="i()">ins</a>'))
      .to eq('<p>written<a href="/i" title="data-mce-type" onclick="i()">ins</a></p>')
  end

  it 'returns the text data-mce-type and no mark of the editor in the tree format' do
    open_editor_as
    content = '<p><a href="/x" title="the data-mce-type attribute" onclick="go()">link</a></p>'

    tree = page.evaluate_script(<<~JS, content)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return new tinymce.html.Serializer({}, editor.schema).serialize(editor.getContent({ format: 'tree' }));
      })(arguments[0])
    JS

    expect(tree).to eq(content)
  end

  # TinyMCE gives its own elements a data-mce-type attribute with the value bookmark or
  # format-caret. It read each element with that attribute as its own, and removes the attribute
  # at each save.
  it 'removes a data-mce-type attribute of the content and keeps the other attributes of its element' do
    open_editor_as

    expect(through_the_editor('<p><a href="/x" data-mce-type="foo" onclick="go()">link</a></p>'))
      .to eq('<p><a href="/x" onclick="go()">link</a></p>')
    expect(through_the_editor('<p><img src="/favicon.ico" DATA-MCE-TYPE="x" alt="" onerror="a()" /></p>'))
      .to eq('<p><img src="/favicon.ico" alt="" onerror="a()" /></p>')
    expect(insert_at_caret('<p>written</p>', '<a href="/i" data-mce-type="x" onclick="i()">ins</a>'))
      .to eq('<p>written<a href="/i" onclick="i()">ins</a></p>')
  end

  it 'still reads an element with the data-mce-type value of a selection mark as an element of TinyMCE' do
    open_editor_as

    expect(through_the_editor('<p>a<span data-mce-type="bookmark" id="mce_1_start"></span>b</p>')).to eq('<p>ab</p>')
    expect(through_the_editor('<p><a href="/x" data-mce-type="bookmark" onclick="go()">link</a></p>'))
      .to eq('<p>link</p>')
  end

  it 'still removes the URL attributes of a start tag with the text data-mce-type for another role' do
    open_editor_as_writer

    expect(through_the_editor('<p><a href="/x" title="the data-mce-type attribute" onclick="go()">link</a></p>'))
      .to eq('<p><a title="the data-mce-type attribute">link</a></p>')
  end

  # The anchor plugin of TinyMCE gives an empty named anchor with no href value a contenteditable
  # attribute, and removes it at a save. The mark of an empty href value hid that element from the
  # plugin, so its attribute went into the content.
  it 'stores no contenteditable attribute on an empty named anchor with an empty href attribute' do
    open_editor_as

    ['<p><a id="z" href=""></a></p>', '<p><a name="n" href="" onclick="x()"></a></p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
  end

  # A filter of the serializer of TinyMCE removes an href or src attribute with an empty value at
  # each save. A browser reads such a value as the URL of the page.
  it 'keeps an href or src attribute with an empty value, also after a second save' do
    open_editor_as

    ['<p><a href="" onclick="go()">go</a></p>', '<p><img src="" alt="" data-src="/lazy.png" /></p>',
     '<p><a href=""></a>text</p>', '<p>a<sub href=""></sub>b</p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
    expect(insert_at_caret('<p>written</p>', '<a href="" class="k">ins</a>'))
      .to eq('<p>written<a href="" class="k">ins</a></p>')
  end

  # TinyMCE writes each style attribute again, and writes no style attribute with no declaration.
  it 'still removes a style attribute that holds no declaration' do
    open_editor_as

    expect(through_the_editor('<p style="">a</p><p style="bogus">b</p>').delete("\n")).to eq('<p>a</p><p>b</p>')
  end

  it 'still removes an href attribute with an empty value for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(through_the_editor('<p><a href="" class="k">go</a></p>')).to eq('<p><a class="k">go</a></p>')
  end

  # TinyMCE also removes or moves an element that is no block, where its rules do not permit the
  # element in its parent. A browser keeps these elements in their place.
  it 'keeps an element in a parent where the rules of TinyMCE do not permit it' do
    open_editor_as

    ['<div><dt class="t">x</dt><dd>y</dd></div>', '<dl><div class="row"><dt>t</dt><dd>d</dd></div></dl>',
     '<ul class="u"><span class="s">x</span><li>y</li></ul>',
     '<select class="s"><option value="1"><span class="flag">x</span> one</option></select>',
     '<li class="i">x</li>', '<div><figcaption class="f">x</figcaption></div>', '<p><rt class="r">x</rt></p>',
     '<p><option class="o">x</option></p>', '<div><legend class="l">x</legend></div>'].each do |content|
      expect(through_the_editor(content).delete("\n")).to eq(content)
    end
  end

  # With the fix_list_elements setting of Camaleon, TinyMCE moves a list that is directly in a list
  # into the li element before it. A browser keeps such a list in its place.
  it 'keeps a list that is directly in a list in its place' do
    open_editor_as

    ['<ul><li>a</li><ul><li>b</li></ul></ul>', '<ul><ul><li>b</li></ul></ul>',
     '<ol class="o"><li>1</li><ul class="u"><li>2</li></ul><li>3</li></ol>'].each do |content|
      expect(through_the_editor(content).delete("\n")).to eq(content)
    end
    expect(insert_at_caret('<p>written</p>', '<ul><li>x</li><ul><li>y</li></ul></ul>'))
      .to eq('<p>written</p><ul><li>x</li><ul><li>y</li></ul></ul>')
  end

  # TinyMCE joins a pasted list with the list of the caret, and reads only the li elements of the
  # pasted list. So a paste into a list item still gets the repair of TinyMCE.
  it 'moves a list that is directly in a list into an li element only in a paste into a list item' do
    open_editor_as

    pasted = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        var paste = function (content, selector, markup) {
          editor.setContent(content);
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector(selector).firstChild, 3);
          editor.execCommand('mceInsertClipboardContent', false, { content: markup });
          return editor.getContent().replace(/\\n/g, '');
        };
        return [paste('<ul><li>one</li></ul>', 'li', '<ul><li>x</li><ul><li>y</li></ul></ul>'),
                paste('<ul><li>one</li></ul>', 'li', '<ul><ul><li>y</li></ul></ul>'),
                paste('<p>one</p>', 'p', '<ul><li>x</li><ul><li>y</li></ul></ul>')];
      })()
    JS

    expect(pasted).to eq(['<ul><li>one</li><li>x<ul><li>y</li></ul></li></ul>',
                          '<ul><li>one</li><li style="list-style-type: none;"><ul><li>y</li></ul></li></ul>',
                          '<p>one</p><ul><li>x</li><ul><li>y</li></ul></ul>'])
  end

  it 'still moves a list that is directly in a list into an li element on a page with fix_list_elements' do
    open_editor_as
    page.execute_script(<<~JS)
      $('<textarea id="list_editor"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '#list_editor', fix_list_elements: true }));
    JS
    wait_for_editor('list_editor')

    expect(through_the_editor('<ul><li>a</li><ul><li>b</li></ul></ul>', editor: 'list_editor').delete("\n"))
      .to eq('<ul><li>a<ul><li>b</li></ul></li></ul>')
  end

  it 'still moves a list that is directly in a list into an li element for another role' do
    open_editor_as_writer

    expect(through_the_editor('<ul><li>a</li><ul><li>b</li></ul></ul>').delete("\n"))
      .to eq('<ul><li>a<ul><li>b</li></ul></li></ul>')
  end

  # The parser of TinyMCE reads a script, style, title, meta, param or noscript element as a block.
  # So it removed the white space beside such an element between two words. The serializer wrote a
  # line feed before and after three of them, which a page shows as a space.
  it 'keeps the white space beside an element that shows nothing, and adds none' do
    open_editor_as

    ['<p>a<script>x()</script>b</p>', '<p>a <script>x()</script> b</p>',
     '<p><strong>a</strong> <style>p{}</style> <i>b</i></p>', '<p><strong>a</strong><style>p{}</style><i>b</i></p>',
     '<p>a <title>t</title> b</p>', '<p>a <meta content="y" itemprop="x" /> b</p>',
     '<p>a <param name="x" value="y" /> b</p>', '<p>one <noscript>n</noscript> two</p>',
     '<p>word<a href="/x"><script>x()</script>link</a></p>',
     "<p>a</p>\n<script>x()</script>\n<p>b</p>", "<script>a()</script>\n<script>b()</script>",
     "<div>\n<p>a</p>\n<script>x()</script>\n<p>b</p>\n</div>"].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
    # A line feed that an earlier save wrote between two words is a space on the page.
    expect(through_the_editor("<p>a\n<script>x()</script>\nb</p>")).to eq('<p>a <script>x()</script> b</p>')
    expect(through_the_editor('<div><p>a</p> <script>x()</script> <p>b</p></div>'))
      .to eq("<div>\n<p>a</p>\n<script>x()</script>\n<p>b</p>\n</div>")
  end

  # White space can also be a character reference, such as "&#32;". The editor read only the characters.
  it 'keeps the white space that a character reference gives beside an element that shows nothing' do
    open_editor_as

    { '<p>a&#32;<script>x()</script>b</p>' => '<p>a <script>x()</script>b</p>',
      '<p>a&#10;<style>p{}</style>&Tab;b</p>' => '<p>a <style>p{}</style> b</p>',
      '<p>a&#32<meta name="m" />&#x20;b</p>' => '<p>a <meta name="m" /> b</p>',
      "<p>a&##{'0' * 40}32;<meta name=\"m\" />&##{'0' * 40}32;b</p>" => '<p>a <meta name="m" /> b</p>' }
      .each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
  end

  # The markup of an insert can start or end with such an element. The word at the other side of the white
  # space is then in the document, and not in the markup. The editor read only the markup.
  it 'keeps the white space beside an element that shows nothing at the start and at the end of an insert' do
    open_editor_as

    { ' <style>p{}</style>b' => '<p>x <style>p{}</style>by</p>',
      'b<style>p{}</style> ' => '<p>xb<style>p{}</style> y</p>',
      '<script>a()</script> b' => '<p>x<script>a()</script> by</p>',
      '<em><noscript>n</noscript> b</em>' => '<p>x<em><noscript>n</noscript> b</em>y</p>' }.each do |markup, stored|
      expect(insert_at_caret('<p>xy</p>', markup, caret: 'p')).to eq(stored)
    end
  end

  # TinyMCE makes a non-breaking space of a space at the end of a paste. With another space before the
  # element, a page showed two spaces.
  it 'keeps one space at the end of a paste that ends with an element that shows nothing' do
    open_editor_as
    paste_at = lambda do |content, selector, offset, markup|
      page.evaluate_script(<<~JS, content, selector, offset, markup)
        (function (content, selector, offset, markup) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector(selector).firstChild, offset);
          editor.execCommand('mceInsertClipboardContent', false, { content: markup });
          return editor.getContent();
        })(arguments[0], arguments[1], arguments[2], arguments[3])
      JS
    end

    expect(paste_at.call('<p><b>a</b>b</p>', 'strong', 1, 'c <style>p{}</style> '))
      .to eq('<p><strong>ac <style>p{}</style></strong>b</p>')
    # At the start of a line, white space shows nothing.
    expect(paste_at.call('<p>a</p>', 'p', 0, ' <meta name="m"> ')).to eq('<p>a</p>')
    # The space of the content before the caret counts too.
    expect(paste_at.call('<p>a <b>y</b></p>', 'p', 2, '<style>p{}</style> '))
      .to eq('<p>a <style>p{}</style><strong>y</strong></p>')
    expect(paste_at.call('<p>a<b>y</b></p>', 'p', 1, ' <style>p{}</style> <param name="p"> '))
      .to eq('<p>a <style>p{}</style> <param name="p" /><strong>y</strong></p>')
    # A code element keeps each white-space character.
    expect(paste_at.call('<p><code>xy</code></p>', 'code', 1, 'c <style>p{}</style> '))
      .to eq('<p><code>xc <style>p{}</style> y</code></p>')
  end

  # TinyMCE moves a loose text out of a table element. The editor marks the space beside that text with a comment,
  # which then stood between two blocks. The serializer wrote a line feed at each side of it.
  it 'writes one line feed between a title element and a text that TinyMCE moves out of a table' do
    open_editor_as

    expect(through_the_editor('<table>a <title>t</title></table>')).to eq("<p>a</p>\n<title>t</title>")
    expect(through_the_editor('<table><title>t</title> a</table>')).to eq("<title>t</title>\n<p>a</p>")
    expect(through_the_editor('<table>a <meta name="m"><title>t</title> b</table>'))
      .to eq("<p>a</p>\n<meta name=\"m\" />\n<title>t</title>\n<p>b</p>")
  end

  # TinyMCE moves a pasted param element out of an inline element, and removes the space of the content before it.
  it 'keeps the space before the caret in an inline element at a paste of a param element and a space' do
    open_editor_as
    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p><b>a y</b></p>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector('strong').firstChild, 2);
        editor.execCommand('mceInsertClipboardContent', false, { content: '<param name="p"> ' });
        return editor.getContent();
      })()
    JS

    expect(content).to end_with('<param name="p" /><strong> y</strong></p>')
  end

  # The pattern for white space stopped with an error at about ten million characters.
  it 'reads twelve million spaces beside a script element for a role without post_content_unfiltered_html' do
    open_editor_as_writer
    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>a' + new Array(12000001).join(' ') + '<script>x()</script>b</p>');
        return editor.getContent();
      })()
    JS

    expect(content).to eq('<p>a b</p>')
  end

  # Such elements can stand side by side, also with a comment between them. The editor read the
  # neighbour as a block, so a space went, and the serializer added a line feed.
  it 'keeps the white space beside two elements that show nothing, and beside a comment' do
    open_editor_as

    # TinyMCE removes an element such as <b></b>, and the space beside it went too.
    expect(through_the_editor('<p>a<script>x()</script><b></b> b</p>')).to eq('<p>a<script>x()</script> b</p>')
    expect(through_the_editor('<p>a <b></b><script>x()</script>b</p>')).to eq('<p>a <script>x()</script>b</p>')
    # It ignores an end tag with no start tag.
    expect(through_the_editor('<p>a<script>x()</script></b> b</p>')).to eq('<p>a<script>x()</script> b</p>')
    ['<p>a<script>x()</script><script>y()</script>b</p>', '<p>a<meta name="m" /> <meta name="n" />b</p>',
     '<p>a<!-- c --> <script>x()</script>b</p>', '<p>a<script>x()</script> <!-- c -->b</p>',
     '<p>a<script>x()</script> <my-tag>b</my-tag></p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
  end

  # For each such element, the editor reads its neighbours up to one that shows something. The speed of the machine
  # changes each time, so the example compares two times of one editor.
  it 'writes thousands of script elements in a time that grows with their number' do
    open_editor_as
    few, many = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        return [500, 4000].map(function (count) {
          var times = [];
          editor.setContent(new Array(count + 1).join('<script>1</script>'));
          for (var run = 0; run < 5; run++) {
            var start = performance.now();
            editor.getContent();
            times.push(performance.now() - start);
          }
          return Math.min.apply(null, times);
        });
      })()
    JS

    expect(many).to be < few * 25
  end

  # TinyMCE removes a last br element only after the editor decided on the line feed there. At a read, it
  # keeps a line feed before a title element as a space. The second save then gave other markup.
  it 'stores the line feed beside an element that shows nothing in the same way at each save' do
    open_editor_as

    { '<div>a<script>x()</script><br></div>' => "<div>a<script>x()</script>\n</div>",
      '<p><style>p{}</style><title>t</title>b</p>' => "<p>\n<style>p{}</style><title>t</title>b</p>" }
      .each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
      expect(through_the_editor(stored)).to eq(stored)
    end
    # An insert can leave white space alone between two such elements. The next read removes it.
    insert_at_caret('<p>a</p>', '<script>x()</script> <title>t</title>')
    stored = page.evaluate_script("tinymce.get('post_content').getContent()")
    expect(stored).to eq("<p>a<script>x()</script>\n<title>t</title>\n</p>")
    expect(through_the_editor(stored)).to eq(stored)
  end

  # A save writes a line feed between two such elements, and the empty line after them as a br element. The
  # editor read that line feed as content, and the second save stored one more empty line for it.
  it 'adds no empty line between two top-level elements that show nothing before a br element' do
    open_editor_as

    ['<script>a()</script><title>t</title><br>', '<style>.a{}</style><param name="p"><br>',
     '<title>t</title><meta name="m" content="c"><br>'].each do |markup|
      stored = through_the_editor(markup)

      expect(stored.scan('<br />').length).to eq(1)
      expect(through_the_editor(stored)).to eq(stored)
    end
    expect(through_the_editor('<p>a <script>x()</script><br />b</p>')).to eq('<p>a <script>x()</script><br />b</p>')
  end

  # The editor of another role removes such an element, and TinyMCE also removed the white space
  # beside it. The two words then stood together.
  it 'keeps the white space beside an element that shows nothing for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    %w[script style title].each do |name|
      expect(through_the_editor("<p>a<#{name}>x</#{name}> b</p>")).to eq('<p>a b</p>')
      expect(through_the_editor("<p>a <#{name}>x</#{name}> b</p>")).to eq('<p>a b</p>')
    end
    { '<p>a <meta name="q">b</p>' => '<p>a b</p>', '<p>a<style>x</style>b</p>' => '<p>ab</p>',
      '<p>a <style>x</style> <script>y</script> b</p>' => '<p>a b</p>', '<p> <style>x</style> b</p>' => '<p>b</p>',
      '<p>a</p> <style>x</style> <p>b</p>' => '<p>a</p><p>b</p>',
      'a <noscript>n</noscript> <noscript>m</noscript> b' =>
        '<p>a</p><noscript>n</noscript><noscript>m</noscript><p>b</p>' }.each do |written, stored|
      expect(through_the_editor(written).delete("\n")).to eq(stored)
    end
    noscript = '<p>a <noscript>x</noscript> b</p>'
    expect(through_the_editor(through_the_editor(noscript))).to eq(noscript)
    expect(through_the_editor("<pre>a\n<style>x</style>\n  b</pre>")).to eq("<pre>a\n\n  b</pre>")
    expect(through_the_editor("<p><code>a<style>x</style>\n  b</code></p>")).to eq("<p><code>a\n  b</code></p>")
  end

  # As for a trusted role, the word at the other side of the white space can be beside the caret.
  it 'keeps the white space beside an element that shows nothing in an insert for another role' do
    open_editor_as_writer

    { ' <style>p{}</style>b' => '<p>x by</p>', 'b<style>p{}</style> ' => '<p>xb y</p>',
      'a <script>a()</script> b' => '<p>xa by</p>',
      '<em><noscript>n</noscript> b</em>' => '<p>x<em><noscript>n</noscript> b</em>y</p>' }.each do |markup, stored|
      expect(insert_at_caret('<p>xy</p>', markup, caret: 'p')).to eq(stored)
    end
    # An image or a processing instruction beside the caret shows something too.
    image = '<img src="/favicon.ico" alt="" />'
    expect(insert_at_caret("<p>#{image}</p>", ' <style>p{}</style>b')).to eq("<p>#{image} b</p>")
    expect(insert_at_caret('<p><?php echo 1 ?></p>', ' <style>p{}</style>b')).to eq('<p><?php echo 1 ?> b</p>')
    # A code element keeps each white-space character, also that of an insert.
    expect(insert_at_caret('<p><code>xy</code></p>', ' <style>p{}</style> ', caret: 'code'))
      .to eq('<p><code>x  y</code></p>')
  end

  # TinyMCE can read the markup after an empty processing instruction into that instruction.
  it 'stores no mark of the editor in the text of a processing instruction' do
    open_editor_as

    expect(insert_at_caret('<p>x</p>', '<?php ?> <meta name="m">')).not_to include('cama-')
  end

  # TinyMCE keeps a param element of a table cell in the document, and removes the white space before it at a
  # save.
  it 'keeps the white space beside a param element in a table cell for another role' do
    open_editor_as_writer
    cell = '<table><tbody><tr><td>b <span> <param name="p"> w</span></td></tr></tbody></table>'

    expect(through_the_editor(cell).delete("\n")).to include('<td>b <span>w</span></td>')
  end

  # TinyMCE reads a noscript element as a block, and keeps it in a pre element.
  it 'keeps the white space beside a noscript element that goes into a pre element for another role' do
    open_editor_as_writer

    expect(insert_at_caret('<pre>xy</pre>', ' <noscript>n</noscript> b', caret: 'pre'))
      .to eq('<pre>x <noscript>n</noscript> by</pre>')
  end

  # A paste can replace a text that starts in one paragraph and ends in another.
  it 'keeps the white space at the two ends of a paste over two paragraphs for another role' do
    open_editor_as_writer
    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), range = editor.dom.createRng();
        editor.setContent('<p>xa</p><p>by</p>');
        editor.focus();
        range.setStart(editor.getBody().firstChild.firstChild, 1);
        range.setEnd(editor.getBody().lastChild.firstChild, 1);
        editor.selection.setRng(range);
        editor.execCommand('mceInsertClipboardContent', false, { content: ' <style>p{}</style>one<meta name="m"> ' });
        return editor.getContent();
      })()
    JS

    expect(content).to eq('<p>x one y</p>')
  end

  # The editor of that role also removes an svg element, and its tag makes no node in the tree of TinyMCE. The
  # title element in it was then directly beside the white space.
  it 'keeps the white space beside an svg element that holds an element that shows nothing for another role' do
    open_editor_as_writer

    { '<p>Go <svg><title>t</title><path d="M0 0"></path></svg> now</p>' => '<p>Go now</p>',
      '<p>one <svg><style>p{}</style></svg>two</p>' => '<p>one two</p>' }.each do |written, stored|
      expect(through_the_editor(written)).to eq(stored)
    end
  end

  # The editor of another role keeps a noscript element. White space that stands alone between that element
  # and an inline element went, so the texts of two links stood together.
  it 'keeps the white space between an inline element and a noscript element for another role' do
    open_editor_as_writer

    ['<p><span>a</span> <noscript>x</noscript> <span>b</span></p>',
     '<p><a href="/x">a</a> <noscript>x</noscript>b</p>',
     '<div><i class="icon"></i> <noscript>x</noscript> text</div>',
     # TinyMCE writes the line feed after the processing instruction, so it is no space of the author.
     "<p><?php echo 1 ?>\n<noscript>x</noscript>b</p>"].each do |content|
      expect(through_the_editor(content)).to eq(content)
    end
    # TinyMCE leaves an empty text beside such an element, for example after an insert there.
    stored = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>a <noscript>x</noscript> b</p>');
        editor.getBody().querySelector('noscript').nextSibling.splitText(0);
        return editor.getContent();
      })()
    JS
    expect(stored).to eq('<p>a <noscript>x</noscript> b</p>')
  end

  it 'reads a character reference of white space beside an element that shows nothing for another role' do
    open_editor_as_writer

    ['<p>a&#32;<style>x</style>&Tab;b</p>', '<p>a<meta name="q">&#10;b</p>'].each do |written|
      expect(through_the_editor(written)).to eq('<p>a b</p>')
    end
  end

  # The editor of another role also removes an element such as <b></b>. The space beside it was then a
  # paragraph of its own, which a save stored as an empty line. In other content, the second save
  # removed a space that the first save kept.
  it 'stores no white space between two elements that show nothing for another role' do
    open_editor_as_writer

    { '<p>a</p><b></b> <script>x()</script> <b></b><p>b</p>' => '<p>a</p><p>b</p>',
      '<template> <style>x</style></template><p>b</p>' => '<p>b</p>',
      '<p>a <b> <script>x()</script></b></p>' => '<p>a</p>',
      '<p>a <em class="e"><meta name="m"> </em>b</p>' => '<p>a b</p>',
      '<p>a<em class="e"> <script>x()</script> </em> b</p>' => '<p>a b</p>',
      '<p>a<em> <meta name="m"></em><script>x()</script> <b> <meta name="m"> </b>c</p>' => '<p>a c</p>',
      '<p><em> <meta name="m"></em> b</p>' => '<p>b</p>',
      # A browser draws no space at the end of a button.
      '<p><button>go </button> <script>x()</script> b</p>' => '<p><button>go</button> b</p>',
      '<p><button>go </button><script>x()</script><span> </span>b</p>' => '<p><button>go</button><span> </span>b</p>',
      '<p>a <?php echo 1 ?> <script>x()</script> b</p>' => '<p>a <?php echo 1 ?> b</p>',
      '<p><span>a</span> <meta name="m"><noscript>n</noscript></p>' =>
        '<p><span>a</span><noscript>n</noscript></p>' }.each do |written, stored|
      expect(through_the_editor(written).delete("\n")).to eq(stored)
      expect(through_the_editor(stored).delete("\n")).to eq(stored)
    end
  end

  # The list plugin of TinyMCE reads each child of a ul or ol element as a list item. It gave the
  # name li to a child with another name, and stopped with an error at a text or a comment there.
  describe 'a change of a list with a child that is no li element' do
    # Puts the caret after the first character of the text, and runs the command, if any.
    def in_the_list(content, text, command = nil)
      page.evaluate_script(<<~JS, content, text, command)
        (function (content, text, command) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.undoManager.clear();
          editor.undoManager.add();
          editor.focus();
          var walker = document.createTreeWalker(editor.getBody(), NodeFilter.SHOW_TEXT), node = walker.nextNode();
          while (node && node.nodeValue !== text) node = walker.nextNode();
          editor.selection.setCursorLocation(node, 1);
          editor.nodeChanged();
          if (command) editor.execCommand(command);
          return editor.getContent().replace(/\\n/g, '');
        })(arguments[0], arguments[1], arguments[2])
      JS
    end

    def content_now
      page.evaluate_script("tinymce.get('post_content').getContent().replace(/\\n/g, '')")
    end

    it 'puts a child that is no li element into an li element before a list command' do
      open_editor_as
      links = '<ul class="nav"><a href="/x">one</a><a href="/y">two</a></ul>'
      item = '<li><a href="/x">one</a><a href="/y">two</a></li>'

      expect(in_the_list(links, 'one', 'Indent'))
        .to eq(%(<ul><li style="list-style-type: none;"><ul class="nav">#{item}</ul></li></ul>))
      expect(in_the_list(links, 'one', 'InsertOrderedList')).to eq(%(<ol class="nav">#{item}</ol>))
      %w[Outdent InsertUnorderedList RemoveList].each do |command|
        expect(in_the_list(links, 'one', command)).to eq('<p><a href="/x">one</a><a href="/y">two</a></p>')
      end
      expect(in_the_list('<ul><div class="d">one</div><div>two</div></ul>', 'one', 'InsertOrderedList'))
        .to eq('<ol><li><div class="d">one</div></li><li><div>two</div></li></ol>')
      expect(in_the_list('<ul id="k"><li>keep</li><b>bold</b></ul><p>between</p><ul><a href="/x">one</a></ul>', 'one',
                         'Indent'))
        .to start_with('<ul id="k"><li>keep</li><strong>bold</strong></ul><p>between</p>')
    end

    # The keys go to the document of the editor, as the keys of an author do.
    it 'puts a child that is no li element into an li element before a key that changes the list' do
      open_editor_as
      mixed = '<ul><li>first</li><a href="/x">one</a></ul>'

      in_the_list(mixed, 'one')
      page.driver.browser.action.send_keys(:tab).perform
      expect(content_now).to eq('<ul><li>first<ul><li><a href="/x">one</a></li></ul></li></ul>')
      page.execute_script("var manager = tinymce.get('post_content').undoManager; manager.undo(); manager.undo();")
      expect(content_now).to eq(mixed)

      # TinyMCE puts a caret mark of its own at the start of a link, so these keys go into a b element.
      in_the_list('<ul class="nav"><b>one</b></ul>', 'one')
      page.driver.browser.action.send_keys(:enter).perform
      expect(content_now).to eq('<ul class="nav"><li><strong>o</strong></li><li><strong>ne</strong></li></ul>')

      in_the_list('<ul><li>first</li><b>one</b></ul>', 'one')
      page.driver.browser.action.send_keys('X').perform
      expect(content_now).to eq('<ul><li>first</li><strong>oXne</strong></ul>')
    end

    # A comment after a list in the list has no li element beside it, and a list can hold only a
    # script element. The plugin stopped with an error at the first, and made an li element of the
    # second.
    it 'gives a child that shows nothing to the nearest li element, or keeps its own li element' do
      open_editor_as

      expect(in_the_list('<ul><li>a</li><ul><li>b</li></ul><!--c--></ul>', 'b', 'Outdent'))
        .to eq('<ul><li>a<!--c--></li><li>b</li></ul>')
      expect(in_the_list('<ul><script>var a=1;</script></ul>', 'var a=1;', 'InsertOrderedList'))
        .to eq('<ol><li><script>var a=1;</script></li></ol>')
    end

    # A form element gives a control with the name parentNode as its parentNode property. The walk
    # to the parents of each list then did not end, at each key that can change a list.
    it 'reads the parents of a list in a form with a control that has the name parentNode' do
      open_editor_as

      in_the_list('<p>caret</p><form><input name="parentNode"><ul><li>a</li></ul></form>', 'caret')
      page.execute_script("tinymce.get('post_content').fire('keydown', { keyCode: 13 });")
      expect(content_now).to include('<form><input name="parentNode" type="text" /><ul><li>a</li></ul></form>')
    end

    # A fired event runs the listener of the editor and removes no character. So the list shows the
    # change of the listener alone.
    it 'puts a child that is no li element into an li element before the Backspace key and the Delete key' do
      open_editor_as

      [8, 46].each do |key|
        in_the_list('<ul><li>first</li><a href="/x">one</a></ul>', 'one')
        page.execute_script("tinymce.get('post_content').fire('keydown', { keyCode: #{key} });")
        expect(content_now).to eq('<ul><li>first</li><li><a href="/x">one</a></li></ul>')
      end
    end

    # A template element between two list items can hold the items of a script of the page, such as
    # an Alpine x-for list. TinyMCE leaves it in its place at these three keys.
    it 'leaves a template element between two list items in its place at the Enter, Backspace and Delete keys' do
      open_editor_as
      list = '<ul><li>one</li><template x-for="i in items"><li x-text="i"></li></template><li>two</li></ul>'

      [13, 8, 46].each do |key|
        in_the_list(list, 'two')
        page.execute_script("tinymce.get('post_content').fire('keydown', { keyCode: #{key} });")
        expect(content_now).to include('<li>one</li><template x-for="i in items"><li x-text="i"></li></template><li>')
      end
    end

    # The list plugin deletes the content of a template element in a list at the Tab key and at a
    # list command. So there the element still goes into the li element before it.
    it 'moves a template element of a list into the li element before it at the Tab key and at a list command' do
      open_editor_as
      template = '<template x-for="i in items"><li x-text="i"></li></template>'
      list = "<ul><li>one</li>#{template}<li>two</li></ul>"

      in_the_list(list, 'two')
      page.execute_script("tinymce.get('post_content').fire('keydown', { keyCode: 9 });")
      expect(content_now).to eq("<ul><li>one#{template}<ul><li>two</li></ul></li></ul>")
      expect(in_the_list(list, 'two', 'Outdent')).to eq("<ul><li>one#{template}</li></ul><p>two</p>")
    end

    # At the Backspace key at the start of a list, the list plugin makes a paragraph of the first item. It
    # then reads each child of the list as an item. When it joins the last item of an inner list with another
    # item, it removes a list that TinyMCE reads as empty. A template element in the list went both times.
    it 'keeps a template element of a list at each place of the Backspace key and the Delete key' do
      open_editor_as
      template = '<template x-for="i in items"><li x-text="i"></li></template>'
      key_at = lambda do |content, text, offset, key|
        in_the_list(content, text)
        page.execute_script(<<~JS, offset, key)
          var editor = tinymce.get('post_content');
          editor.selection.setCursorLocation(editor.selection.getRng().startContainer, arguments[0]);
          editor.fire('keydown', { keyCode: arguments[1] });
        JS
        content_now
      end
      list = "<ul><li>one</li>#{template}<li>two</li></ul>"
      inner = "<ul><li>one<ol><li>two</li>#{template}</ol></li></ul>"

      expect(key_at.call(list, 'one', 0, 8)).to eq("<p>one#{template}</p><ul><li>two</li></ul>")
      expect(key_at.call("<ol>#{template}<li>one</li></ol>", 'one', 0, 8)).to include(template)
      expect(key_at.call(inner, 'two', 0, 8)).to eq("<ul><li>onetwo<ol>#{template}</ol></li></ul>")
      expect(key_at.call(inner, 'one', 3, 46)).to eq("<ul><li>onetwo<ol>#{template}</ol></li></ul>")
      # Here the first item joins the item of the list before it, and its list stays.
      expect(key_at.call("<ul><li>zero</li></ul>#{list}", 'one', 0, 8))
        .to eq("<ul><li>zeroone</li></ul><ul>#{template}<li>two</li></ul>")
      # At each other place, the keys change no list.
      [[list, 'one', 1, 8], [list, 'one', 1, 46], [inner, 'two', 1, 8], [inner, 'one', 1, 46]].each do |place|
        expect(key_at.call(*place)).to eq(place.first)
      end
    end

    # A browser joins the paragraph with the last item of the list before it, and removes what stands between
    # the two. The keys go to the document of the editor, as the keys of an author do.
    it 'keeps a template element that ends a list when a key joins the paragraph after the list with its last item' do
      open_editor_as
      template = '<template x-for="i in items"><li x-text="i"></li></template>'
      key_at = lambda do |content, text, offset, key|
        in_the_list(content, text)
        page.execute_script(<<~JS, offset)
          var editor = tinymce.get('post_content');
          editor.selection.setCursorLocation(editor.selection.getRng().startContainer, arguments[0]);
        JS
        page.driver.browser.action.send_keys(key).perform
        content_now
      end
      list = "<ul><li>one</li><!-- c -->#{template}#{template}</ul><p>two</p>"

      expect(key_at.call(list, 'two', 0, :backspace)).to eq("<ul><li>onetwo</li>#{template}#{template}</ul>")
      expect(key_at.call(list, 'one', 3, :delete)).to eq("<ul><li>onetwo</li>#{template}#{template}</ul>")
      expect(key_at.call("<dl><dt>one</dt>#{template}</dl><p>two</p>", 'two', 0, :backspace))
        .to eq("<dl><dt>onetwo</dt>#{template}</dl>")
      expect(key_at.call("<ul><li>one#{template}</li></ul><p>two</p>", 'two', 0, :backspace))
        .to eq("<ul><li>onetwo#{template}</li></ul>")
      # The template element stands before the first item here, and that item goes.
      expect(key_at.call("<p>one</p><ul>#{template}<li>two</li><li>three</li></ul>", 'one', 3, :delete))
        .to eq("<p>onetwo</p><ul>#{template}<li>three</li></ul>")
    end

    # The element of an inline editor stays in the page after the page removes the editor.
    it 'leaves no listener for the delete keys on the element of a removed inline editor' do
      open_editor_as
      page.execute_script(<<~JS)
        $('<div id="inline_editor"><p>a</p></div>').appendTo('body');
        tinymce.init(cama_get_tinymce_settings({ selector: '#inline_editor', inline: true }));
      JS
      wait_for_editor('inline_editor')
      errors = page.evaluate_script(<<~JS)
        (function () {
          var element = document.getElementById('inline_editor'), errors = [];
          var listener = function (e) { errors.push(e.message); };
          tinymce.get('inline_editor').remove();
          window.addEventListener('error', listener);
          element.dispatchEvent(new InputEvent('beforeinput', { inputType: 'deleteContentBackward' }));
          window.removeEventListener('error', listener);
          return errors;
        })()
      JS

      expect(errors).to eq([])
    end

    # After each key, TinyMCE moves a caret at the start of a text into the node before that text. The next
    # insert stopped with an error, or broke that node.
    it 'inserts a block beside a node that shows nothing after a key at the start of the text after it' do
      open_editor_as
      ['<!-- c -->', '<template x-for="i in items"><li x-text="i"></li></template>'].each do |hidden|
        in_the_list("<ul>#{hidden}<li>one</li><li>two</li></ul>", 'one')
        page.execute_script(<<~JS)
          var editor = tinymce.get('post_content');
          editor.selection.setCursorLocation(editor.selection.getRng().startContainer, 0);
        JS
        page.driver.browser.action.send_keys(:backspace).perform
        page.execute_script("tinymce.get('post_content').insertContent('<hr />');")

        expect(content_now).to eq("<p>#{hidden}</p><hr /><p>one</p><ul><li>two</li></ul>")
      end
      in_the_list('<p><style>p{}</style>one</p>', 'one')
      page.execute_script(<<~JS)
        var editor = tinymce.get('post_content');
        editor.selection.setCursorLocation(editor.selection.getRng().startContainer, 0);
        editor.fire('keyup', { keyCode: 36 });
        editor.insertContent('<hr />');
      JS
      expect(content_now).to eq('<p><style>p{}</style></p><hr /><p>one</p>')
    end

    # The list plugin reads a child that is no li element as an item. Only after the editor put that child into
    # an li element, the caret is at the start of an item.
    it 'keeps a template element at the Backspace key at the start of a list that starts with a text or a block' do
      open_editor_as
      template = '<template x-for="i in items"><li x-text="i"></li></template>'
      backspace = lambda do |content|
        in_the_list(content, 'one')
        page.execute_script(<<~JS)
          var editor = tinymce.get('post_content');
          editor.selection.setCursorLocation(editor.selection.getRng().startContainer, 0);
          editor.fire('keydown', { keyCode: 8 });
        JS
        content_now
      end

      expect(backspace.call("<ul>one#{template}<li>two</li></ul>")).to eq("<p>one#{template}</p><ul><li>two</li></ul>")
      expect(backspace.call("<ul><p>one</p>#{template}</ul>")).to include(template)
      # The comments around the template element stay on their sides of it.
      expect(backspace.call("<ul><!-- a -->#{template}<!-- b --><li>one</li><li>two</li></ul>"))
        .to eq("<p><!-- a -->#{template}<!-- b -->one</p><ul><li>two</li></ul>")
    end

    # The caret can be in an element, for example before an image. There, the list plugin changes no list.
    it 'changes no list at the Backspace key with the caret in an element, as the list plugin' do
      open_editor_as
      list = '<ul><template x-for="i in items"><li x-text="i"></li></template>' \
             '<li><img src="/favicon.ico" alt="" />z</li></ul>'

      in_the_list(list, 'z')
      page.execute_script(<<~JS)
        var editor = tinymce.get('post_content');
        editor.selection.setCursorLocation(editor.getBody().querySelector('ul > li'), 0);
        editor.fire('keydown', { keyCode: 8 });
      JS
      expect(content_now).to eq(list)
    end

    # A list command can make a list around a template element. The next key then added an undo level for the
    # attribute that the editor gives the template element.
    it 'adds no undo level at a key that changes nothing after a command makes a list' do
      open_editor_as
      content = '<p>a<template><li>t</li></template></p>'
      state = page.evaluate_script(<<~JS, content)
        (function (content) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.undoManager.clear();
          editor.undoManager.add();
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector('p').firstChild, 1);
          editor.execCommand('InsertUnorderedList');
          editor.setDirty(false);
          editor.fire('keydown', { keyCode: 46 });
          editor.undoManager.add();
          var dirty = editor.isDirty();
          editor.undoManager.undo();
          return [dirty, editor.getContent().replace(/\\n/g, '')];
        })(arguments[0])
      JS

      expect(state).to eq([false, content])
    end

    # The editor gives a template element in a list an attribute that TinyMCE reads as content. An attribute of
    # the author with that name, and a text with that name, are not from the editor.
    it 'removes only its own data-mce-bookmark attribute at a save' do
      open_editor_as
      content = '<p data-mce-bookmark="x">a</p><pre>&lt;i data-mce-bookmark="1"&gt;</pre>' \
                '<ul><li>b</li><template><li>c</li></template></ul>'
      after_undo = page.evaluate_script(<<~JS, content)
        (function (content) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.undoManager.clear();
          editor.undoManager.add();
          editor.insertContent('Q');
          editor.undoManager.add();
          editor.undoManager.undo();
          return editor.getContent().replace(/\\n/g, '');
        })(arguments[0])
      JS

      expect(through_the_editor(content).delete("\n")).to eq(content)
      expect(after_undo).to eq(content)
    end

    # The documents for a plugin developer name the two places that hold the attribute.
    it 'holds its data-mce-bookmark attribute in the raw format and in a PreProcess event' do
      open_editor_as
      seen = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content'), seen = {};
          editor.setContent('<ul><li>b</li><template><li>c</li></template></ul>');
          editor.on('PreProcess', function (e) { seen.pre = e.node.innerHTML; });
          seen.content = editor.getContent();
          seen.raw = editor.getContent({ format: 'raw' });
          return seen;
        })()
      JS

      expect(seen['pre']).to include('<template data-mce-bookmark="cama-mark-')
      expect(seen['raw']).to include('<template data-mce-bookmark="cama-mark-')
      expect(seen['content']).not_to include('data-mce-bookmark')
    end

    # The list plugin reads an item only to the first list in it. A template element after that list went.
    it 'keeps a template element after an item that holds a list at a list command' do
      open_editor_as
      template = '<template x-for="i in items"><li x-text="i"></li></template>'

      expect(in_the_list("<ul><li>one<ul><li>two</li></ul></li>#{template}<li>three</li></ul>", 'three', 'Indent'))
        .to include("<li>one#{template}<ul>")
    end

    it 'runs a list command on a list with a text or a comment for another role' do
      open_editor_as_writer

      expect(in_the_list('<ul>text<li>item</li></ul>', 'item', 'Indent'))
        .to eq('<ul><li>text<ul><li>item</li></ul></li></ul>')
      expect(in_the_list('<ul><!-- c --><li>one</li></ul>', 'one', 'Indent'))
        .to eq('<ul><li style="list-style-type: none;"><ul><li><!-- c -->one</li></ul></li></ul>')
    end
  end

  # The media plugin shows a media element as a placeholder, and a browser moves that placeholder
  # out of an svg or math element. There, a browser reads a video element as an SVG element.
  it 'keeps a media element in an svg or math element in its place' do
    open_editor_as

    ['<p><svg class="p"><video class="c">x</video></svg></p>',
     '<p><math><mrow><iframe src="about:blank"></iframe></mrow></math></p>',
     '<p><svg><g><object class="o" data="/o.swf"></object></g></svg></p>',
     '<p><svg class="s"><audio src="/a.mp3" onplay="p()"></audio><circle r="1"></circle></svg></p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
    expect(insert_at_caret('<p>written</p>', '<svg class="i"><video class="c">x</video></svg>'))
      .to eq('<p>written<svg class="i"><video class="c">x</video></svg></p>')
  end

  # A part of an svg or math element can hold HTML, such as a foreignObject element. A media
  # element there is a media element.
  it 'still shows a media element in a part of an svg element that holds HTML as a placeholder' do
    open_editor_as

    result = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p><svg><foreignObject><video src="/v.mp4"></video></foreignObject></svg></p>');
        return [editor.getBody().querySelectorAll('svg img.mce-object-video').length, editor.getContent()];
      })()
    JS

    expect(result).to eq([1, '<p><svg><foreignobject><video src="/v.mp4" width="300" height="150"></video>' \
                             '</foreignobject></svg></p>'])
  end

  # TinyMCE makes a span element of a font element, and a browser moves a span element out of an svg
  # element. The elements after it then left the svg element too.
  it 'keeps a font element in an svg or math element in its place' do
    open_editor_as

    ['<p><svg><font class="k">t<use href="#a"></use></font><g></g></svg></p>',
     '<p><svg><font><font>a</font>b</font></svg></p>', '<p><math><font>t</font></math></p>'].each do |content|
      expect(through_the_editor(content)).to eq(content)
    end
    expect(through_the_editor('<p><font color="red">t</font> <svg><desc><font size="3">u</font></desc></svg></p>'))
      .to eq('<p><span style="color: red;">t</span> ' \
             '<svg><desc><span style="font-size: medium;">u</span></desc></svg></p>')
    # A browser reads the first of two attributes with one name.
    expect(through_the_editor('<p><svg><font style="color: red;" style="color: blue;"></font></svg></p>'))
      .to eq('<p><svg><font style="color: red;"></font></svg></p>')
    # A browser ends the svg element before the div element, so the font element is an HTML element.
    expect(through_the_editor('<svg><div>x</div><font>f</font></svg>').delete("\n"))
      .to eq('<p><svg></svg></p><div>x</div><p><span>f</span></p>')
  end

  # TinyMCE reads the content of a title element as raw text, so the media plugin gets no element.
  it 'shows no placeholder for a video element in a title element of an svg element' do
    open_editor_as
    content = '<p><svg><title><video src="/favicon.ico"></video></title></svg></p>'

    expect(through_the_editor(content)).to eq(content)
    expect(page.evaluate_script("tinymce.get('post_content').getBody().querySelectorAll('img').length")).to eq(0)
  end

  # The HTML parser of a browser moves some elements out of their parent. The rules of TinyMCE stay
  # for those elements.
  it 'still applies the rules of TinyMCE to an element that a browser moves' do
    open_editor_as

    expect(through_the_editor('<p><a href="/1">one <a href="/2">two</a></a></p>'))
      .to eq('<p><a href="/1">one </a><a href="/2">two</a></p>')
    expect(through_the_editor('<ul><li class="a">a<li class="b">b</li></li></ul>').delete("\n"))
      .to eq('<ul><li class="a">a</li><li class="b">b</li></ul>')
  end

  # A browser ends a p element before a block. TinyMCE puts a p element around an inline element at
  # the top level. So the editor makes a div element of a p element that holds a block.
  # - A p element of the content that holds such an element is split as a browser splits it. The end
  #   tag of that p element then makes an empty paragraph, and a save writes it as a br element.
  it 'writes a top-level inline element that holds a block in a div element, and splits such a p element' do
    open_editor_as
    link = '<a href="/x"><div>block</div></a>'
    split = '<a href="/x"></a></p><div><a href="/x">block</a></div><br />'
    stored = ->(content) { through_the_editor(content).delete("\n") }

    expect(stored.call("<p class=\"lead\">#{link}</p>")).to eq("<p class=\"lead\">#{split}")
    expect(stored.call("lead #{link} tail")).to eq("<div>lead #{link} tail</div>")
    expect(stored.call("<p>#{link}</p>")).to eq("<p>#{split}")
    expect(stored.call("<div>#{link}</div>")).to eq("<div>#{link}</div>")
    button = '<p><button class="b"><div>x</div></button></p>'
    expect(stored.call(button)).to eq(button)
  end

  # A browser moves a div element out of an svg element, and then ends the p element around the two.
  # The end tag of that p element then makes an empty paragraph, and a save writes it as a br element.
  # A part of an svg or math element that holds HTML keeps its block.
  it 'splits a p element around an svg or math element that loses a block, as a browser does' do
    open_editor_as
    stored = ->(content) { through_the_editor(content).delete("\n") }

    { '<p>x<svg><g><p>b</p></g></svg>y</p>' => '<p>x<svg><g></g></svg></p><p>b</p><p>y</p><br />',
      '<p class="k"><math><mrow><div>b</div></mrow></math></p>' =>
        '<p class="k"><math><mrow></mrow></math></p><div>b</div><br />',
      '<p><svg><span>s<div>b</div></span></svg></p>' => '<p><svg></svg><span>s</span></p><div>b</div><br />',
      '<p><svg><foreignObject><div>b</div></foreignObject></svg></p>' =>
        '<p><svg><foreignobject><div>b</div></foreignobject></svg></p>',
      '<p><math><mtext><div>b</div></mtext></math></p>' => '<p><math><mtext><div>b</div></mtext></math></p>',
      '<p><math><annotation-xml encoding="text/html"><div>b</div></annotation-xml></math></p>' =>
        '<p><math><annotation-xml encoding="text/html"><div>b</div></annotation-xml></math></p>',
      '<p><svg><section>b</section></svg></p>' => '<p><svg><section>b</section></svg></p>' }.each do |written, expected|
      expect(stored.call(written)).to eq(expected)
      expect(stored.call(expected)).to eq(expected)
    end
  end

  # An svg element can also hold a block in a part that holds HTML, and keep that block. Without the div
  # element around it, the next read put a p element there, and the second save stored it.
  # - A browser moves the pre element out of the svg element. TinyMCE then puts a p element around the
  #   svg element.
  it 'keeps the div element around an svg element that keeps one block and loses another' do
    open_editor_as
    stored = ->(content) { through_the_editor(content).delete("\n") }
    svg = '<svg><foreignobject><p>x</p></foreignobject></svg>'

    expect(stored.call('<svg><foreignObject><p>x</p></foreignObject><pre>z</pre></svg>'))
      .to eq("<p>#{svg}</p><pre>z</pre>")
    ["<div>#{svg}<pre>z</pre></div>", "#{svg}<a class=\"k\"><div>d</div></a>"].each do |content|
      expect(stored.call(content)).to eq(content)
    end
  end

  # A save writes an empty paragraph as a br element. At the next read, TinyMCE puts that br element and the
  # inline element after it into one element. The second save stored a div element around them.
  it 'stores an empty paragraph before an inline element that holds a block in the same way at each save' do
    open_editor_as
    stored = through_the_editor('<p></p><a class="k"><div>d</div></a>')

    expect(stored).to start_with("<br />\n<a class=\"k\">")
    expect(through_the_editor(stored)).to eq(stored)
    # A br element between two texts keeps the div element, as before.
    content = '<div>one<br /><a class="k"><div>d</div></a></div>'
    expect(through_the_editor(content).delete("\n")).to eq(content)
  end

  # At the next read, TinyMCE puts the inline element and the br elements after it into one p element. It then
  # removes the last br element of that p element, so each save stored one empty line less.
  it 'keeps the empty lines after an inline element that holds a block at each save' do
    open_editor_as
    link = '<a href="/x"><div>card</div></a>'
    stored = ->(content) { through_the_editor(content).delete("\n") }

    ["#{link}<br><br>", "<div>#{link}<br /><br /></div>"].each do |content|
      expect(stored.call(content)).to eq("<div>#{link}<br /><br /></div>")
    end
    # TinyMCE removes one last br element at the first read, as in each other block.
    expect(stored.call("#{link}<br>")).to eq(link)
    # A save writes an empty paragraph as a br element, so it gives the same place.
    paragraphs = "<div>#{link}</div><br /><p>after</p>"
    expect(stored.call("#{link}<p></p><p>after</p>")).to eq(paragraphs)
    expect(stored.call(paragraphs)).to eq(paragraphs)
  end

  # The schema of TinyMCE does not know a search element, and a browser ends a p element before it.
  # TinyMCE puts a p element around such an element at the top level, and each save then added br
  # elements. For the editor of a trusted role, a search element is a block.
  it 'returns a search element as written, also after a second save' do
    open_editor_as
    form = '<p>a</p><search><label>q</label> <input name="q" type="text" /></search>'

    ['<search>text</search>', form].each do |content|
      stored = through_the_editor(content).delete("\n")

      expect(stored).to eq(content)
      expect(through_the_editor(stored).delete("\n")).to eq(content)
    end
    # A browser ends the p element before the search element. TinyMCE puts a div element around the search
    # element and the text after it.
    expect(through_the_editor('<p>a<search>b</search>c</p>')).to eq("<p>a</p>\n<div><search>b</search>c</div>\n<br />")
  end

  # The mark that the editor gives such a div element is in the document of the editor only.
  it 'stores no mark of the editor on a div element that takes the place of a p element' do
    open_editor_as

    result = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<a href="/x"><div>block</div></a>');
        return [editor.getBody().innerHTML, editor.getContent()];
      })()
    JS

    expect(result[0]).to include('data-cama-block')
    expect(result[1].delete("\n")).to eq('<a href="/x"><div>block</div></a>')
  end

  # A copy from the editor of a trusted role can bring its marks to the editor of another role.
  it 'removes a mark of another editor from a div or p element for a role that is not trusted' do
    open_editor_as_writer

    copied = '<div data-cama-block="cama-mark-0a1b2c">a</div><p data-cama-root="cama-mark-0a1b2c">b</p>'
    expect(through_the_editor(copied).delete("\n")).to eq('<div>a</div><p>b</p>')
  end

  # A save removed these attributes with each value, so an attribute of the author went too.
  def expect_the_values_of_the_author
    %w[block root rest class lf first].each do |name|
      attribute = "data-cama-#{name}=\"hero\""
      ["<div #{attribute}>a</div>", "<p #{attribute}>a</p>", "<pre #{attribute}>\n\nabc</pre>"].each do |content|
        expect(through_the_editor(through_the_editor(content))).to eq(content)
      end
    end
    # The editor marks these elements, and the mark holds the value of the author.
    expect(through_the_editor('<p><a class="" data-cama-class="hero">a</a></p>'))
      .to include('class=""', 'data-cama-class="hero"')
    expect(through_the_editor("<pre data-cama-lf=\"hero\">\nabc</pre>")).to eq("<pre data-cama-lf=\"hero\">\nabc</pre>")
    expect(insert_at_caret('<p data-cama-rest="hero">one</p>',
                           '<hr />')).to eq('<p data-cama-rest="hero">one</p><hr />')
  end

  it 'keeps the value of the author in an attribute with the name of an editor mark' do
    open_editor_as

    expect_the_values_of_the_author
    card = '<a href="/x"><div>b</div></a>'
    expect(through_the_editor("<div data-cama-block=\"hero\">#{card}</div>").delete("\n"))
      .to eq("<div data-cama-block=\"hero\">#{card}</div>")
    # An insert of such an element into a paragraph with no content makes a div element of that
    # paragraph, with the mark of the editor. The mark holds the value of the author.
    expect(insert_at_caret('<p data-cama-block="hero"></p>', card)).to eq("<div data-cama-block=\"hero\">#{card}</div>")
    expect(page.evaluate_script("tinymce.get('post_content').getBody().innerHTML"))
      .to match(/data-cama-block="cama-mark-[0-9a-z]+:hero"/)
    expect(through_the_editor('<p>x<strong data-cama-block="hero"></strong></p>'))
      .to eq('<p>x<strong data-cama-block="hero"></strong></p>')
  end

  it 'keeps the value of the author in an attribute with the name of a mark for a role that is not trusted' do
    open_editor_as_writer

    expect_the_values_of_the_author
  end

  # A script or a copy can give an editor the document of another editor, with its marks.
  it 'stores no mark of the document of another editor' do
    open_editor_as
    page.execute_script(<<~JS)
      $('<textarea id="second_editor"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '#second_editor' }));
    JS
    wait_for_editor('second_editor')
    document, stored = page.evaluate_script(<<~JS)
      (function () {
        var first = tinymce.get('post_content'), second = tinymce.get('second_editor');
        first.setContent('<a href="/x"><div>b</div></a><pre>\\nc</pre><table class=""><tbody><tr><td>d</td></tr></tbody></table>');
        second.setContent(first.getBody().innerHTML);
        return [first.getBody().innerHTML, second.getContent()];
      })()
    JS

    expect(document).to include('data-cama-block="cama-mark-', 'data-cama-lf="cama-mark-',
                                'data-cama-class="cama-mark-')
    expect(stored).not_to include('data-cama-')
  end

  # The HTML parser of a browser moves a block out of some elements. The rules of TinyMCE stay for
  # those elements.
  it 'still moves a block out of a p element and out of a table element' do
    open_editor_as

    expect(through_the_editor('<p class="lead"><span class="s">a</span><div>x</div></p>').delete("\n"))
      .to eq('<p class="lead"><span class="s">a</span></p><div>x</div><br />')
    expect(through_the_editor('<table class="t"><p>x</p></table>').delete("\n"))
      .to eq('<p>x</p><table class="t"></table>')
  end

  it 'still removes an a element around a div element for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    content = through_the_editor('<a href="/x" class="card"><div class="body">text</div></a>')

    expect(content).to eq('<div class="body">text</div>')
    expect(through_the_editor('<div><dt class="t">x</dt><dd>y</dd></div>')).to eq('<div>xy</div>')
  end

  # An insert at the caret is what the keep choice of the paste dialog box does.
  it 'keeps an element that holds a block in the markup that a script puts in at the caret' do
    open_editor_as
    card = '<a href="/x" class="card" onclick="c()"><div class="body">card</div></a>'

    expect(insert_at_caret('<p>one</p><p></p>', card)).to eq("<p>one</p>#{card}")
    expect(insert_at_caret('<p>ab</p>', card, caret: 'p')).to eq("<div>a#{card}b</div>")
    expect(insert_at_caret('<h2>ab</h2>', card, caret: 'h2')).to eq("<h2>a#{card}b</h2>")
  end

  # For an insert, TinyMCE parses the top block of the caret again. The elements of that block
  # must stay, and TinyMCE must still split the inline elements around the caret.
  it 'still splits the inline elements around the caret for an insert of a block' do
    open_editor_as
    card = '<a href="/x" class="card"><div class="body">card</div></a>'

    expect(insert_at_caret('<p><strong>ab</strong></p>', '<div>x</div>', caret: 'strong'))
      .to eq('<p><strong>a</strong></p><div>x</div><p><strong>b</strong></p>')
    expect(insert_at_caret("<div class=\"row\">#{card}<p><strong>ab</strong></p></div>", '<p>x</p>', caret: 'strong'))
      .to eq("<div class=\"row\">#{card}<p><strong>a</strong></p><p>x</p><p><strong>b</strong></p></div>")
  end

  # A heading and a pre element take text and no block in the rules of TinyMCE. An insert of a block
  # must split such an element around the caret, as in each other editor. The paste plugin of
  # TinyMCE inserts a paste the same way. A heading that holds a block already keeps the insert.
  it 'still splits a heading or a pre element around the caret for an insert of a block' do
    open_editor_as
    card = '<a href="/x" class="card"><div class="body">card</div></a>'

    expect(insert_at_caret('<h2>ab</h2>', '<p>x</p>', caret: 'h2')).to eq('<h2>a</h2><p>x</p><h2>b</h2>')
    expect(insert_at_caret('<h2><strong>ab</strong></h2>', '<p>x</p>', caret: 'strong'))
      .to eq('<h2><strong>a</strong></h2><p>x</p><h2><strong>b</strong></h2>')
    expect(insert_at_caret('<pre>ab</pre>', '<hr />', caret: 'pre')).to eq('<pre>a</pre><hr /><pre>b</pre>')
    expect(insert_at_caret("<h2>#{card}ab</h2>", '<p>x</p>')).to eq("<h2>#{card}ab<p>x</p></h2>")

    pasted = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<h2>ab</h2>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector('h2').firstChild, 1);
        editor.execCommand('mceInsertClipboardContent', false, { content: '<p>one</p><p>two</p>' });
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS
    expect(pasted).to eq('<h2>a</h2><p>one</p><p>two</p><h2>b</h2>')
  end

  # The paste plugin of TinyMCE parses each paste with a parser of its own, before the insert.
  # After the paste, the rules of TinyMCE apply again.
  it 'keeps an element that holds a block in a paste' do
    open_editor_as
    card = '<a href="/x" class="card"><div class="body">card</div></a>'

    result = page.evaluate_script(<<~JS, card)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p><p></p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: markup });
        return [editor.getContent().replace(/\\n/g, ''), editor.schema.isValidChild('a', 'div')];
      })(arguments[0])
    JS

    expect(result).to eq(["<p>one</p>#{card}", false])
  end

  # At a paste of one list into a list item, TinyMCE reads only the li elements of the pasted list.
  describe 'a paste of a list into a list item' do
    def paste_into(content, selector, markup)
      page.evaluate_script(<<~JS, content, selector, markup)
        (function (content, selector, markup) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector(selector).firstChild, 1);
          editor.execCommand('mceInsertClipboardContent', false, { content: markup });
          return editor.getContent().replace(/\\n/g, '');
        })(arguments[0], arguments[1], arguments[2])
      JS
    end

    def paste_into_item(markup)
      paste_into('<ul><li>ab</li></ul>', 'li', markup)
    end

    it 'puts each child that is no li element into an li element' do
      open_editor_as

      { '<ul><a href="/x">item</a></ul>' => '<li><a href="/x">item</a></li>',
        '<ul><span class="x">t</span><li>new</li></ul>' => '<li><span class="x">t</span></li><li>new</li>',
        '<ul><li>x</li><div class="k">y</div><li>z</li></ul>' => '<li>x</li><li><div class="k">y</div></li><li>z</li>',
        '<ul><li>x</li><img src="/favicon.ico" alt="" /></ul>' =>
          '<li>x</li><li><img src="/favicon.ico" alt="" /></li>',
        '<ul><li>x</li>one <b>two</b></ul>' => '<li>x</li><li>one <strong>two</strong></li>' }.each do |markup, items|
        expect(paste_into_item(markup)).to eq("<ul><li>a</li>#{items}<li>b</li></ul>")
      end
      # A paste into a paragraph, and a paste with a paragraph after the list, keep the list as written.
      list = '<ul><span class="x">t</span><li>new</li></ul>'
      expect(paste_into('<p>ab</p>', 'p', list)).to eq("<p>a</p>#{list}<p>b</p>")
      expect(paste_into_item("#{list}<p>c</p>")).to eq("<ul><li>a#{list}<p>c</p>b</li></ul>")
    end

    # TinyMCE drops a node after the list when that node shows nothing, also an element with an attribute.
    it 'keeps an element with an attribute and only white space after the list' do
      open_editor_as

      expect(paste_into_item('<ul><li>x</li></ul><span class="k"> </span>'))
        .to eq('<ul><li>a<ul><li>x</li></ul><span class="k"> </span>b</li></ul>')
    end

    # With the caret in an inline element, TinyMCE runs no node filter for the paste.
    it 'keeps each child of the list at a caret in an inline element' do
      open_editor_as
      pasted = '<ul><a href="/x">item</a><li>x</li><ul><li>in</li></ul>text</ul>'

      expect(paste_into('<ul><li><strong>ab</strong></li></ul>', 'strong', pasted))
        .to eq('<ul><li><strong>a</strong></li><li><a href="/x">item</a></li><li>x<ul><li>in</li></ul></li>' \
               '<li>text</li><li><strong>b</strong></li></ul>')
    end

    it 'puts a child that shows nothing into the li element beside it' do
      open_editor_as

      { '<ul><style>p{}</style><li>x</li></ul>' => '<li><style>p{}</style>x</li>',
        '<ul><li>x</li><style>p{}</style><li>y</li></ul>' => '<li>x<style>p{}</style></li><li>y</li>',
        '<ul><template><li>t</li></template><li>x</li></ul>' => '<li><template><li>t</li></template>x</li>',
        # With no content in the only li element, TinyMCE stopped with an error.
        '<ul><br class="k" /><li></li></ul>' => '<li><br class="k" /></li>' }.each do |markup, items|
        expect(paste_into_item(markup)).to eq("<ul><li>a</li>#{items}<li>b</li></ul>")
      end
    end

    it 'keeps a text in the list, and a text or an image after the list, for another role' do
      open_editor_as_writer

      expect(paste_into_item('<ul><li>x</li>text</ul>')).to eq('<ul><li>a</li><li>x</li><li>text</li><li>b</li></ul>')
      ['text', '<img src="/favicon.ico" alt="" />', '<hr class="k" />'].each do |after|
        expect(paste_into_item("<ul><li>x</li></ul>#{after}")).to eq("<ul><li>a<ul><li>x</li></ul>#{after}b</li></ul>")
      end
      # White space or an empty block after the list is no content.
      ["\n", '<p></p>', '<br />'].each do |after|
        expect(paste_into_item("<ul><li>x</li></ul>#{after}")).to eq('<ul><li>a</li><li>x</li><li>b</li></ul>')
      end
    end

    # TinyMCE drops only one node after the list, and then puts the li elements of the list beside the item. A second
    # br element is a line break of the author, so the list goes into the item, and the two br elements stay.
    it 'keeps two br elements after the list' do
      open_editor_as_writer

      expect(paste_into_item('<ul><li>x</li></ul><br /><br />'))
        .to eq('<ul><li>a<ul><li>x</li></ul><br /><br />b</li></ul>')
    end
  end

  # No insert follows a paste that a later paste listener cancels. A timer then ends the time of
  # the paste.
  it 'applies the rules of TinyMCE again after a paste that a later paste listener cancels' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.on('PastePreProcess', function (e) { e.preventDefault(); });
      editor.execCommand('mceInsertClipboardContent', false, { content: '<p>pasted <b>x</b></p>' });
    JS
    page.evaluate_async_script('setTimeout(arguments[0], 20)')

    expect(page.evaluate_script("tinymce.get('post_content').schema.isValidChild('a', 'div')")).to be(false)
  end

  # A save has its own time for the rules of a trusted role. When the time of a paste ended during
  # that save, the end of the save started those rules again, and nothing ended them.
  it 'applies the rules of TinyMCE again after a paste whose time ends during a save' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      var inserts = function () {
        editor.off('PreProcess', inserts);
        editor.execCommand('mceInsertContent', false, { content: '<i>n</i>', paste: true });
      };
      editor.on('PastePreProcess', function () { editor.on('PreProcess', inserts); editor.getContent(); });
      editor.execCommand('mceInsertClipboardContent', false, { content: '<p>pasted <b>x</b></p>' });
    JS
    page.evaluate_async_script('setTimeout(arguments[0], 20)')

    expect(page.evaluate_script("tinymce.get('post_content').schema.isValidChild('a', 'div')")).to be(false)
  end

  # With such a listener, the paste plugin puts the paste into a document of its own. The browser moved
  # the block out of the p element there, and the a element lost its block.
  # - The editor of a trusted role reads a paste as a browser reads it. So a p element around such an
  #   element is split as a browser splits it, as with no such listener.
  it 'keeps an element that holds a block in a paste when a page has a PastePostProcess listener' do
    open_editor_as
    page.execute_script("tinymce.get('post_content').on('PastePostProcess', function () {})")
    card = '<a href="/x"><div>card</div></a>'
    split = '<a href="/x"></a></p><div><a href="/x">card</a></div>'

    { "<p>#{card}</p>" => "<p>#{split}", "<p class=\"k\">t#{card}</p>" => "<p class=\"k\">t#{split}",
      "<p>x</p>#{card}" => "<p>x</p>#{card}" }.each do |markup, stored|
      page.execute_script(<<~JS, markup)
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: arguments[0] });
      JS
      page.evaluate_async_script('setTimeout(arguments[0], 20)')

      content = page.evaluate_script("tinymce.get('post_content').getContent()")
      expect(content.delete("\n")).to eq("<p>one</p>#{stored}")
    end
  end

  # TinyMCE puts an li element with no list into a ul element of its own, after it split each p element at
  # its blocks. The editor then removed the p element, and a save lost the inline element in it.
  it 'keeps a link around a list item, and splits a p element at a list item, for another role' do
    open_editor_as_writer
    stored = ->(content) { through_the_editor(content).delete("\n") }
    link = '<li><a href="/x">one</a></li>'

    ['<a href="/x"><li>one</li></a>', '<ul><a href="/x"><li>one</li></a></ul>'].each do |written|
      content = stored.call(written)
      expect(content).to include("<ul>#{link}</ul>")
      expect(stored.call(content)).to eq(content)
    end
    { '<p class="k">a<li>b</li>c</p>' => '<p class="k">a</p><ul><li>b</li></ul><p class="k">c</p>',
      '<p><li>b</li></p>' => '<ul><li>b</li></ul>',
      '<p><li>b</li><br class="x"></p>' => '<ul><li>b</li></ul><p><br class="x" /></p>',
      '<p class="k"><li></li></p>' => '<p class="k"></p><ul><li></li></ul>',
      '<p id="i" class="k"> <li>a</li> <li>b</li></p>' => '<p id="i" class="k"></p><ul><li>a</li><li>b</li></ul>',
      '<p id="i">a<li>b</li></p>' => '<p id="i">a</p><ul><li>b</li></ul>',
      '<p><li>b</li><br><li>c</li></p>' => '<ul><li>b</li></ul><br /><ul><li>c</li></ul>' }.each do |written, expected|
      expect(stored.call(written)).to eq(expected)
      expect(stored.call(expected)).to eq(expected)
    end
    # TinyMCE gives each element of an insert an attribute of its own.
    expect(insert_at_caret('<p>x</p>', '<p><li>a</li></p>')).to eq('<p>x</p><ul><li>a</li></ul>')
    # During an insert, the paragraph at the caret has an attribute of the editor.
    expect(insert_at_caret('<p>x</p>', '<p>n</p><li>a</li>')).to eq('<p>x</p><p>n</p><ul><li>a</li></ul>')
  end

  # With a child rule of a plugin, TinyMCE keeps a block in a p element. The browser moved it out, and
  # left an empty p element at each side.
  it 'stores no empty line beside a block that a plugin permits in a p element, for another role' do
    open_editor_as_writer
    page.execute_script("tinymce.get('post_content').schema.addValidChildren('+p[article]')")

    expect(through_the_editor('<p><article>a</article></p>')).to eq('<article>a</article>')
    # A non-breaking space is content.
    expect(through_the_editor('<p>&nbsp;<article>a</article></p>').delete("\n"))
      .to eq('<div>&nbsp;<article>a</article></div>')
    expect(through_the_editor('<p class="k">x<article>a</article>y</p>').delete("\n"))
      .to eq('<div class="k">x<article>a</article>y</div>')
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.on('PastePostProcess', function () {});
      editor.setContent('<p>one</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
      editor.execCommand('mceInsertClipboardContent', false, { content: '<p>x<article>a</article></p>' });
    JS
    content = page.evaluate_script("tinymce.get('post_content').getContent()")
    expect(content.delete("\n")).to eq('<p>one</p><div>x<article>a</article></div>')
    expect(insert_at_caret('<p>one</p>', '<p>n</p><article>a</article>'))
      .to eq('<p>one</p><p>n</p><article>a</article>')
  end

  # A paste listener that a plugin adds after the listener of Camaleon can run a command. That
  # command gets the rules of TinyMCE. The paste plugin must still parse the paste with the rules
  # of a trusted role.
  it 'keeps an element that holds a block in a paste when a later paste listener runs a command' do
    open_editor_as
    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.on('PastePreProcess', function () { editor.execCommand('mceAddUndoLevel'); });
        editor.setContent('<p>one</p><p></p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: '<a href="/x" class="card"><div class="body">card</div></a>' });
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS

    expect(content).to eq('<p>one</p><a href="/x" class="card"><div class="body">card</div></a>')
  end

  # An insert of a later paste listener is such a command too. Only the insert of the paste ends the
  # time of the paste.
  it 'keeps an element that holds a block in a paste when a later paste listener inserts content' do
    open_editor_as
    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.on('PastePreProcess', function () { editor.insertContent('<span class="note">n</span>'); });
        editor.setContent('<p>one</p><p></p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: '<a href="/x" class="card"><div class="body">card</div></a>' });
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS

    expect(content).to include('<a href="/x" class="card"><div class="body">card</div></a>')
  end

  # An insert that stops with an error gives no ExecCommand event, and a timer ends its time. After
  # two such inserts in one task, the first one stayed in the list of the inserts.
  it 'ends the time of each insert that stopped with an error' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content'), stop = function () { throw new Error('stop'); };
      editor.setContent('<p>one</p>');
      editor.on('SetContent', stop);
      for (var i = 0; i < 2; i++) { try { editor.insertContent('<span>x</span>'); } catch (error) {} }
      editor.off('SetContent', stop);
    JS
    page.evaluate_async_script('setTimeout(arguments[0], 20)')
    empty = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        return editor.dom.isEmpty(editor.dom.create('div', {}, '<p><span class="x"></span></p>').firstChild);
      })()
    JS

    expect(empty).to be(true)
  end

  # A listener of an insert can start another insert. It can also call the parser before TinyMCE
  # removes the selected content. The first insert must keep its own rules in both cases.
  it 'keeps the rules of an insert when a listener of that insert inserts or parses markup' do
    open_editor_as
    nested, parsed = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), once = true, results = [];
        var inserts = function (e) { if (once && e.selection) { once = false; editor.insertContent('<em>n</em>'); } };
        var parses = function (e) { if (e.selection) editor.parser.parse('<p>x</p>', { isRootContent: true, insert: true }); };
        editor.setContent('<p>start</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.on('BeforeSetContent', inserts);
        editor.insertContent('<a href="/x" class="k"><div>block</div></a>');
        editor.off('BeforeSetContent', inserts);
        results.push(editor.getContent().replace(/\\n/g, ''));
        editor.setContent('<p><em>aaaa</em></p><p><em>bbbb</em></p>');
        var parts = editor.getBody().querySelectorAll('em'), range = editor.dom.createRng();
        range.setStart(parts[0].firstChild, 1);
        range.setEnd(parts[1].firstChild, 2);
        editor.selection.setRng(range);
        editor.on('BeforeSetContent', parses);
        editor.insertContent('<div class="blk">BLOCK</div>');
        editor.off('BeforeSetContent', parses);
        results.push(editor.getContent().replace(/\\n/g, ''));
        return results;
      })()
    JS

    expect(nested).to eq('<div>start<em>n</em><a href="/x" class="k"><div>block</div></a></div>')
    expect(parsed).to eq('<p><em>a</em></p><div class="blk">BLOCK</div><p><em>bb</em></p>')
  end

  # After TinyMCE parsed an insert, a listener of that insert can read other markup with the
  # parser. That call gets the rules for content, and not the names of the insert.
  it 'reads other markup with the rules for content when a listener of an insert parses it' do
    open_editor_as
    outside, inside = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), inside = null;
        var names = function (root) {
          var list = [];
          for (var node = root.firstChild; node; node = node.walk()) list.push(node.name);
          return list.join(',');
        };
        var read = function () {
          return names(editor.parser.parse('<strong class="s"><div>x</div></strong>', { isRootContent: true, forced_root_block: false }));
        };
        var outside = read(), listener = function () { inside = read(); };
        editor.setContent('<p><strong>bold</strong> text</p>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().querySelector('strong').firstChild, 2);
        editor.on('SetContent', listener);
        editor.insertContent('<em>y</em>');
        editor.off('SetContent', listener);
        return [outside, inside];
      })()
    JS

    expect(outside).to eq('strong,div,#text')
    expect(inside).to eq(outside)
  end

  # TinyMCE reads only a String. The editor of a trusted role made the text "undefined" of another
  # value, and a caller then got that text as content.
  it 'gives a value that is no String to the parser of TinyMCE as it is' do
    open_editor_as
    result = page.evaluate_script(<<~JS)
      (function () {
        try {
          tinymce.get('post_content').parser.parse(undefined);
          return 'no error';
        } catch (error) {
          return 'error';
        }
      })()
    JS

    expect(result).to eq('error')
  end

  # After an insert, TinyMCE empties the block of the caret when it holds no content.
  it 'keeps the last block of an insert when it holds only an element with an attribute' do
    open_editor_as

    expect(insert_at_caret('<p>written</p>', '<p>t</p><p><i class="fa fa-check"></i></p>'))
      .to eq('<p>written</p><p>t</p><p><i class="fa fa-check"></i></p>')
    expect(insert_at_caret('<p>written</p>', '<p>t</p><p><em></em></p>')).to eq('<p>written</p><p>t</p>')
    expect(insert_at_caret('<p>written</p>', '<p>t</p><p>last</p>')).to eq('<p>written</p><p>t</p><p>last</p>')
  end

  it 'still empties the last block of an insert for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(insert_at_caret('<p>written</p>', '<p>t</p><p><i class="fa fa-check"></i></p>')).not_to include('fa-check')
  end

  # The keys go to the document of the editor, as the keys of an author do.
  it 'keeps an element that holds a block after the Enter key, a letter and an undo' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<a href="/x" class="card" onclick="c()"><div class="body">text</div></a>');
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().querySelector('.body').firstChild, 2);
      editor.nodeChanged();
    JS
    content = -> { page.evaluate_script("tinymce.get('post_content').getContent().replace(/\\n/g, '')") }

    [:enter, 'X'].each { |key| page.driver.browser.action.send_keys(key).perform }
    expect(content.call)
      .to eq('<a href="/x" class="card" onclick="c()"><div class="body">te</div><div class="body">Xxt</div></a>')

    page.execute_script("var manager = tinymce.get('post_content').undoManager; manager.undo(); manager.undo();")
    expect(content.call).to eq('<a href="/x" class="card" onclick="c()"><div class="body">text</div></a>')
  end

  # After the Enter key, TinyMCE puts the caret before an element that is content, such as an img
  # element. An svg element is content for the editor of a trusted role.
  it 'puts the caret before an svg element after the Enter key, as before an img element' do
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<p>ab<svg width="10" height="10"><circle r="4"></circle></svg></p>');
      editor.focus();
      editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 2);
      editor.nodeChanged();
    JS

    page.driver.browser.action.send_keys(:enter).perform

    caret = page.evaluate_script(<<~JS)
      (function () {
        var range = tinymce.get('post_content').selection.getRng();
        return [range.startContainer.nodeName, range.startOffset];
      })()
    JS
    expect(caret).to eq(['P', 0])
  end

  # TinyMCE cannot take a format off a format element that holds a block, when the selection ends
  # at the end of that block. The command cut the paragraph and then stopped with an error.
  it 'changes nothing when a format command cannot take the format off an element that holds a block' do
    open_editor_as
    run = lambda do |markup, selector, command, value = nil|
      page.evaluate_script(<<~JS, markup, selector, command, value)
        (function (markup, selector, command, value) {
          var editor = tinymce.get('post_content'), error = null;
          editor.setContent(markup);
          editor.focus();
          var text = editor.getBody().querySelector(selector).firstChild, range = editor.dom.createRng();
          range.setStart(text, 2);
          range.setEnd(text, text.nodeValue.length);
          editor.selection.setRng(range);
          try { editor.execCommand(command, false, value); } catch (thrown) { error = String(thrown); }
          return [error, editor.getContent().replace(/\\n/g, ''), editor.selection.getContent({ format: 'text' })];
        })(arguments[0], arguments[1], arguments[2], arguments[3])
      JS
    end
    strong = '<p>before</p><strong class="x" onclick="a()"><p>block in strong</p></strong><p>after</p>'
    two = '<strong class="x"><p>block one</p><p>block two</p></strong>'
    code = '<code class="x"><p>block in code</p></code>'
    span = '<span class="x" style="font-weight: bold;"><p>block in span</p></span>'

    expect(run.call(strong, 'strong p', 'Bold')).to eq([nil, strong, 'ock in strong'])
    expect(run.call(two, 'strong p', 'RemoveFormat')).to eq([nil, two, 'ock one'])
    expect(run.call(code, 'code p', 'mceToggleFormat', 'code')).to eq([nil, code, 'ock in code'])
    expect(run.call(span, 'span p', 'Bold')).to eq([nil, span, 'ock in span'])
    # A command that TinyMCE can do still changes the content.
    expect(run.call(strong, 'strong p', 'Italic')[1]).to include('<p>bl<em>ock in strong</em></p>')
    # The author gets one message for those four errors. The notification holds its text a second
    # time for a screen reader, so the example reads the visible part.
    notes = "[].map.call(document.querySelectorAll('.mce-notification-inner'), function (n) { return n.textContent; })"
    expect(page.evaluate_script(notes)).to eq(['The editor cannot do this format here. The content did not change.'])
  end

  # TinyMCE shows the text of a notification as markup, and gives the same text to a screen reader
  # as text. So an apostrophe of a translation must not become a character reference.
  it 'gives a screen reader the message of a failed format command as the translation has it' do
    site.set_admin_language('it')
    open_editor_as
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.setContent('<strong class="x"><p>block in strong</p></strong>');
      editor.focus();
      var text = editor.getBody().querySelector('strong p').firstChild, range = editor.dom.createRng();
      range.setStart(text, 2);
      range.setEnd(text, text.nodeValue.length);
      editor.selection.setRng(range);
      editor.execCommand('Bold');
    JS
    read = "[].map.call(document.querySelectorAll('.mce-notification [aria-live]'), " \
           'function (n) { return n.textContent; })'

    wait_until { page.evaluate_script(read).any?(&:present?) }
    expect(page.evaluate_script(read))
      .to eq(["L'editor non può applicare questo formato qui. Il contenuto non è cambiato."])
  end

  # TinyMCE fires the NodeChange event in its format methods after the format is done. An error of
  # a listener of that event is no error of the format. The editor of a trusted role took the
  # format off again and showed the error only in the console.
  it 'keeps a format that worked when a listener of the NodeChange event stops with an error' do
    open_editor_as

    result = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), error = null;
        var listener = function (e) { if (e.element && e.element.nodeName === 'STRONG') throw new Error('listener'); };
        editor.setContent('<p>one two</p>');
        editor.focus();
        var text = editor.getBody().firstChild.firstChild, range = editor.dom.createRng();
        range.setStart(text, 0);
        range.setEnd(text, 3);
        editor.selection.setRng(range);
        editor.on('NodeChange', listener);
        try { editor.execCommand('Bold'); } catch (thrown) { error = String(thrown); }
        editor.off('NodeChange', listener);
        return [error, editor.getContent()];
      })()
    JS

    expect(result).to eq(['Error: listener', '<p><strong>one</strong> two</p>'])
  end

  # During a format command, the editor of a trusted role has its own nodeChanged method, which tells
  # if the format is done. After the command, the editor has the earlier method again.
  it 'puts the nodeChanged method of the editor back after a format command' do
    open_editor_as
    methods = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), results = [], ofClass = editor.nodeChanged;
        var bold = function (markup, selector) {
          editor.setContent(markup);
          editor.focus();
          var text = editor.getBody().querySelector(selector).firstChild, range = editor.dom.createRng();
          range.setStart(text, 1);
          range.setEnd(text, text.nodeValue.length);
          editor.selection.setRng(range);
          editor.execCommand('Bold');
        };
        var asBefore = function () {
          return editor.nodeChanged === ofClass && !Object.prototype.hasOwnProperty.call(editor, 'nodeChanged');
        };
        bold('<p>one</p>', 'p');
        results.push(asBefore());
        bold('<strong class="x"><p>block</p></strong>', 'strong p');
        results.push(asBefore());
        var ofPage = editor.nodeChanged = function () { return ofClass.apply(this, arguments); };
        bold('<p>one</p>', 'p');
        results.push(editor.nodeChanged === ofPage);
        delete editor.nodeChanged;
        return results;
      })()
    JS

    expect(methods).to eq([true, true, true])
  end

  # A script can give the editor a selection that holds the html element. The format methods
  # stopped with an error for it, before they called TinyMCE.
  it 'runs a format command for a selection that starts outside the body' do
    open_editor_as

    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), doc = editor.getDoc();
        editor.setContent('<p>one</p><p>two</p>');
        editor.focus();
        doc.getSelection().selectAllChildren(doc.documentElement);
        editor.execCommand('Bold');
        return editor.getContent().replace(/\\n/g, '');
      })()
    JS

    expect(content).to eq('<p><strong>one</strong></p><p><strong>two</strong></p>')
  end

  # An error of a format call that changed no content is no failed format. It goes to the caller,
  # as for another role.
  it 'gives an error of a format call that changed no content to the caller' do
    open_editor_as
    message, content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), message = null;
        editor.setContent('<p>one</p>');
        editor.focus();
        editor.selection.select(editor.getBody().firstChild, true);
        try { editor.formatter.toggle('no_such_format'); } catch (error) { message = String(error); }
        return [message, editor.getContent()];
      })()
    JS

    expect(message).to start_with('TypeError')
    expect(content).to eq('<p>one</p>')
  end

  # After a format command that failed, the editor puts back only the blocks that the command
  # changed. Each other block keeps its nodes, for example the frame of a media preview.
  it 'keeps the nodes of the other blocks when it puts the content back after a format command' do
    open_editor_as
    written = '<p id="before">before</p><strong class="x"><p id="in">text</p></strong><p id="after">after</p>'
    same, content, selected = page.evaluate_script(<<~JS, written)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        editor.focus();
        var body = editor.getBody(), before = body.querySelector('#before'), after = body.querySelector('#after');
        var text = body.querySelector('#in').firstChild, range = editor.dom.createRng();
        range.setStart(text, 2);
        range.setEnd(text, 4);
        editor.selection.setRng(range);
        editor.execCommand('Bold');
        var kept = before === body.querySelector('#before') && after === body.querySelector('#after');
        return [kept, editor.getContent().replace(/\\n/g, ''), editor.selection.getRng().toString()];
      })(arguments[0])
    JS

    expect(same).to be(true)
    expect(content).to eq(written)
    expect(selected).to eq('xt')
  end

  # The editor reads the child nodes of the elements around the selection, to put the selection
  # back. A form control with the name "childNodes" stood for that property of its form.
  it 'puts the selection back after a failed format command in a form with a control named childNodes' do
    open_editor_as
    message, selected = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), message = null;
        editor.setContent('<strong><form><input name="childNodes" />text</form></strong>');
        editor.focus();
        var text = editor.getBody().querySelector('form').lastChild, range = editor.dom.createRng();
        range.setStart(text, 0);
        range.setEnd(text, 4);
        editor.selection.setRng(range);
        try { editor.execCommand('Bold'); } catch (error) { message = String(error); }
        return [message, editor.selection.getRng().toString()];
      })()
    JS

    expect(message).to be_nil
    expect(selected).to eq('text')
  end

  # TinyMCE applies its rule before the other filters of the editor. One of those filters puts a br
  # element into a paragraph with no content, and one gives a font element a style attribute.
  it 'removes an element with no content before another filter of the editor changes it' do
    open_editor_as

    content = through_the_editor('<p>a</p><blockquote><p></p></blockquote><p>x<font></font>y</p>')

    expect(content.delete("\n")).to eq('<p>a</p><p>xy</p>')
  end

  # A filter of TinyMCE reads the parent of each list. It must not get a list that the editor
  # removed with its blockquote.
  it 'removes a blockquote that holds only a list with no content, after another list' do
    open_editor_as

    content = through_the_editor('<ul><li>x</li></ul><blockquote><ul></ul></blockquote>')

    expect(content.delete("\n")).to eq('<ul><li>x</li></ul>')
  end

  # TinyMCE gives each element of an insert an attribute of its own, which is no attribute of the
  # content.
  it 'removes an element with no content from the markup that a script puts in at the caret' do
    open_editor_as

    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>written</p>');
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.insertContent('<blockquote><p></p></blockquote><p>put in<strong class="k"></strong><em></em></p>');
        return editor.getContent();
      })()
    JS

    expect(content.delete("\n")).to eq('<p>written</p><p>put in<strong class="k"></strong></p>')
  end

  # The serializer of the editor removes the last br element of a block. A paragraph that the author
  # emptied holds a br element of the editor.
  it 'removes a block that holds only a br element, or only a paragraph that the author emptied' do
    open_editor_as

    ['<blockquote><br></blockquote>', '<blockquote><p><br data-mce-bogus="1"></p></blockquote>'].each do |block|
      content = page.evaluate_script(<<~JS, "<p>a</p>#{block}")
        (function (html) {
          var editor = tinymce.get('post_content');
          editor.getBody().innerHTML = html;
          return editor.getContent();
        })(arguments[0])
      JS

      expect(content).to eq('<p>a</p>'), block
    end
  end

  # TinyMCE keeps a blockquote whose paragraph holds only a br element. The editor then returns
  # that paragraph as a br element.
  it 'keeps a blockquote that holds a paragraph with only a br element, after another br element' do
    open_editor_as

    content = through_the_editor('<p>a<br>b</p><blockquote><p><br></p></blockquote>')

    expect(content.delete("\n")).to eq('<p>a<br />b</p><blockquote><br /></blockquote>')
  end

  # TinyMCE marks the selection with a span element of its own, which is no content.
  it 'removes an element that holds only a selection mark of the editor' do
    open_editor_as

    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.getBody().innerHTML = '<p>a<strong><span data-mce-type="bookmark" id="mce_1_start"></span></strong>b</p>';
        return editor.getContent();
      })()
    JS

    expect(content).to eq('<p>ab</p>')
  end

  # A page can tell TinyMCE to keep the last br element of a block. TinyMCE then returns a block
  # that holds only a br element.
  it 'keeps a block that holds only a br element when the page keeps the last br element' do
    open_editor_as
    page.execute_script(<<~JS)
      $('<textarea id="br_editor"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '#br_editor', remove_trailing_brs: false }));
    JS
    wait_for_editor('br_editor')

    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('br_editor');
        editor.getBody().innerHTML = '<p>a</p><blockquote><br></blockquote>';
        return editor.getContent();
      })()
    JS

    expect(content.delete("\n")).to eq('<p>a</p><blockquote><br /></blockquote>')
  end

  # TinyMCE removes the last br element of a block at each save, and does not read its attributes.
  it 'keeps a last br element that has an attribute, also after a second save' do
    open_editor_as

    ['<div>text<br style="clear: both;" /></div>', '<ul><li>item<br class="x" /></li></ul>',
     '<p><br class="x" /></p>', '<p><strong><br class="x" /></strong></p>', '<div>a<br class="x" /><br /></div>',
     '<span class="s"><div>d</div><br class="x" /></span>'].each do |written|
      content = through_the_editor(written).delete("\n")

      expect(content).to eq(written)
      expect(through_the_editor(content).delete("\n")).to eq(written)
    end
    expect(through_the_editor('<div>text<br></div>')).to eq('<div>text</div>')
    expect(through_the_editor('<p>a<br class="x"><br data-mce-bogus="1"></p>')).to eq('<p>a<br class="x" /></p>')
  end

  # For a role without that permission, the parse function puts a comment after such a br tag. The
  # serialize function puts a wbr element after such a br element. Neither is in the result.
  it 'keeps a last br element that has an attribute for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    ['<div>text<br style="clear: both;" /></div>', '<p>a<br class="k" /><br /></p>'].each do |content|
      stored = through_the_editor(content)

      expect(stored).to eq(content)
      expect(through_the_editor(stored)).to eq(content)
    end
    expect(through_the_editor('<div>text<br></div>')).to eq('<div>text</div>')
    expect(through_the_editor('<p>a<br class="x"><br data-mce-bogus="1"></p>')).to eq('<p>a<br class="x" /></p>')
    # The editor of that role removes an onclick attribute, and the br element then has none.
    expect(through_the_editor('<p>a<br onclick="x()"></p>')).to eq('<p>a</p>')
    # TinyMCE keeps a tabindex attribute under another name in its document. It writes no class
    # that holds only its own names.
    expect(through_the_editor('<div>text<br tabindex="1"></div>')).to eq('<div>text<br tabindex="1" /></div>')
    expect(through_the_editor('<div>text<br class="mce-item-table"></div>')).to eq('<div>text</div>')
  end

  # A script can give the serializer a DocumentFragment. The result holds what a save stores for the
  # same nodes in an element.
  def serialized_fragment(markup)
    page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var fragment = document.createRange().createContextualFragment(markup), count = fragment.childNodes.length;
        var result = tinymce.get('post_content').serializer.serialize(fragment, { format: 'html' });
        return [result.replace(/\\n$/, ''), fragment.childNodes.length === count];
      })(arguments[0])
    JS
  end

  it 'keeps a last br element and an attribute name of a document fragment that the serializer gets' do
    open_editor_as

    ['<p>a<br class="k" /></p>', '<p @click="a()">x</p>', "<pre>a <code>b</code>\n  c</pre>",
     '<p><a href="" class="k">x</a></p>'].each do |markup|
      expect(serialized_fragment(markup)).to eq([markup, true])
    end
  end

  it 'keeps a last br element of a document fragment for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    ['<p>a<br class="k" /></p>', "<pre>a <code>b</code>\n  c</pre>"].each do |markup|
      expect(serialized_fragment(markup)).to eq([markup, true])
    end
  end

  # The editor puts a comment of its own after a br element with an attribute. After a comment start with no
  # end, that comment gave the start an end. The content then held the comment of the editor.
  # - A browser reads a comment start with no end as a comment to the end of the markup.
  it 'stores no comment of the editor after a comment start with no end' do
    open_editor_as

    expect(through_the_editor('<p>a</p><!--<br class="k">')).to eq("<p>a</p>\n<!--<br class=\"k\">-->")
    # A comment start in the text of a script is no such start.
    expect(through_the_editor('<script><!-- a() </script><p>b<br class="k" /></p>'))
      .to eq("<script><!-- a() </script>\n<p>b<br class=\"k\" /></p>")
  end

  it 'stores no comment of the editor after a comment start with no end for another role' do
    open_editor_as_writer

    expect(through_the_editor('<p>a</p><!--<br class="k">')).to eq("<p>a</p>\n<p>&lt;!--<br class=\"k\" /></p>")
    expect(through_the_editor('<script><!-- a() </script><p>b<br class="k" /></p>')).to eq('<p>b<br class="k" /></p>')
  end

  # TinyMCE keeps two br elements at the end of a block, and does not count a selection mark
  # between them.
  it 'keeps a br element after a br element that has an attribute and a selection mark of TinyMCE' do
    open_editor_as
    mark = '<span data-mce-type="bookmark" id="mce_1_start"></span>'

    expect(through_the_editor(%(<div>a<br class="x">#{mark}<br></div>))).to eq('<div>a<br class="x" /><br /></div>')
  end

  # A template element keeps its children in a fragment of its own. The markup of the document
  # holds them, so a save reads them too.
  it 'keeps an attribute name with other characters and a last br element in a template element' do
    open_editor_as

    ['<div x-data="{ open: false }"><template x-if="open"><p @click.away="open = false">hi</p></template></div>',
     '<ul><template x-for="i in items"><li :key="i" @click="a(i)">x</li></template></ul>',
     '<div><template x-if="a"><template x-if="b"><i @a="1">n</i></template><u @c="2">m</u></template></div>',
     '<div><template><div>text<br style="clear: both;" /></div></template></div>'].each do |written|
      content = through_the_editor(written).delete("\n")

      expect(content).to eq(written)
      expect(through_the_editor(content).delete("\n")).to eq(written)
    end
  end

  # An img element with a name stands for a property of the document of the editor. A form control
  # with a name stands for a property of its form. With the names "implementation" and "attributes",
  # a save and each format command stopped with an error.
  it 'saves, and runs a format command, with an element that has the name of a property' do
    open_editor_as
    written = '<p>text<br class="x" /></p><p><img src="/favicon.ico" alt="" name="implementation" /></p>'
    form = '<form @submit.prevent="send"><select name="attributes"><option>a</option></select><br class="x" /></form>'

    expect(through_the_editor(written).delete("\n")).to eq(written)
    expect(through_the_editor(form).delete("\n")).to eq(form)
    bold = page.evaluate_script(<<~JS, written)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        editor.focus();
        editor.selection.select(editor.getBody().firstChild.firstChild);
        editor.execCommand('Bold');
        return editor.getContent();
      })(arguments[0])
    JS
    expect(bold).to include('<p><strong>text</strong><br class="x" /></p>')
  end

  # An insert reads the elements around the caret, and the elements of the last block of the
  # insert. With a form control that has the name "getElementsByTagName", it stopped with an error.
  it 'inserts markup into a form, and a form, with a control that has the name of a method' do
    open_editor_as
    control = '<input name="getElementsByTagName" type="text" />'

    expect(insert_at_caret("<form>text#{control}</form>", '<b>x</b>', caret: 'form'))
      .to eq("<form>t<strong>x</strong>ext#{control}</form>")
    expect(insert_at_caret('<p>one</p>', "<form>#{control}two</form>"))
      .to eq("<p>one</p><form>#{control}two</form>")
  end

  # After the Enter key at the end of bold text, TinyMCE puts a strong element with no content into
  # the new paragraph. The editor must not store that element.
  it 'stores no format element with no content after the Enter key' do
    open_editor_as

    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p><strong>bold</strong></p>');
        editor.focus();
        editor.selection.setCursorLocation(editor.dom.select('strong')[0].firstChild, 4);
        editor.fire('keydown', { keyCode: 13 });
        return [editor.getBody().querySelectorAll('p').length, editor.getContent()];
      })()
    JS

    expect(content.first).to eq(2)
    expect(content.last.scan('<strong').size).to eq(1)
  end

  # TinyMCE copies a format element with its attributes into the new paragraph. The copy holds only
  # a br element of TinyMCE. The editor stored that copy, and a page showed no empty line for it.
  it 'stores no copy of a format element with an attribute after the Enter key' do
    open_editor_as
    bold = '<p><strong class="x"><em class="y">bold</em></strong></p>'

    content = page.evaluate_script(<<~JS, bold)
      (function (markup) {
        var editor = tinymce.get('post_content'), saved = [];
        editor.setContent(markup);
        editor.focus();
        editor.selection.setCursorLocation(editor.dom.select('em')[0].firstChild, 4);
        editor.fire('keydown', { keyCode: 13 });
        saved.push(editor.getContent());
        editor.insertContent('typed');
        saved.push(editor.getContent());
        return saved;
      })(arguments[0])
    JS

    expect(content.first).to eq("#{bold}\n<br />")
    expect(content.last).to eq("#{bold}\n#{bold.sub('bold', 'typed')}")
  end

  it 'still removes an element with no content for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    expect(through_the_editor('<p>x<strong class="k"></strong>y</p>')).to eq('<p>xy</p>')
  end

  # The editor of a trusted role changes a method of a TinyMCE class, which each editor of the page
  # calls. An editor that the page does not mark keeps the rule of TinyMCE.
  it 'still removes an element with no content in an unmarked field on the page of a trusted editor' do
    open_editor_as_writer('post_content_unfiltered_html')
    page.execute_script(<<~JS)
      $('<textarea id="unmarked_editor"></textarea>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '#unmarked_editor' }));
    JS
    wait_for_editor('unmarked_editor')
    content = '<p>x<strong class="k"></strong>y</p><blockquote class="q"><br></blockquote><h2><em class="e"></em></h2>'

    expect(through_the_editor(content, editor: 'unmarked_editor').delete("\n")).to eq('<p>xy</p><h2>&nbsp;</h2>')
    expect(through_the_editor(content).delete("\n")).to eq(
      '<p>x<strong class="k"></strong>y</p><blockquote class="q"></blockquote><h2><em class="e"></em></h2>'
    )
  end

  # The style parser of TinyMCE removes a script URL and an SVG data: URL from a style attribute. It
  # cuts a URL with no quotes at ";". It also makes a span element of a font element, with a parser
  # of its own that removes those URLs. The editor of a trusted role keeps each of them.
  it 'keeps each URL of a style attribute, and writes a URL with no quotes in quotes' do
    open_editor_as
    content = [%q(<div style="background-image: url('data:image/svg+xml,a');">a</div>),
               '<div style="background: url(data:image/png;base64,AAAA) no-repeat;">b</div>',
               %q(<div style="background: url('javascript:c()');">c</div>),
               %q(<p><font style="background: url('data:image/svg+xml,d');" color="red">d</font></p>)].join

    returned = through_the_editor(content)

    expect(returned).to include("background-image: url('data:image/svg+xml,a');",
                                "background: url('data:image/png;base64,AAAA') no-repeat;",
                                "background: url('javascript:c()');", "background: url('data:image/svg+xml,d');")
    expect(through_the_editor(returned)).to eq(returned)
  end

  # TinyMCE removes such a declaration from a font or strike element, and the editor puts it back.
  # After a longhand such as background-color, the background shorthand resets that longhand.
  it 'keeps the sequence of the declarations of a font or strike element' do
    open_editor_as
    font = %q(<font style="background: url('data:image/svg+xml,d'); background-color: red;" color="blue">d</font>)
    content = "<p>#{font}<strike style=\"background: url('javascript:e()'); color: red;\">e</strike></p>"

    expect(through_the_editor(content)).to include(
      %q(<span style="background: url('data:image/svg+xml,d'); background-color: red; color: blue;">d</span>),
      %q(<span style="background: url('javascript:e()'); color: red; text-decoration: line-through;">e</span>)
    )
  end

  # The test for a declaration that TinyMCE kept read a name such as constructor from the prototype
  # of the object. The editor then stored the text of a function as the value.
  it 'keeps a declaration of a font element with a name of the Object prototype' do
    open_editor_as
    font = '<font style="constructor: expression(1); background: url(javascript:a)">x</font>'

    expect(through_the_editor("<p>#{font}</p>"))
      .to eq(%q(<p><span style="constructor: expression(1); background: url('javascript:a');">x</span></p>))
  end

  # In a URL with no quotes, a backslash takes the next character, also a bracket. The editor ended
  # such a URL at that bracket, and the rest of the value went into the quoted URL.
  it 'keeps a URL with no quotes that holds a bracket after a backslash' do
    open_editor_as
    content = '<div style="background: url(img\(1\).png) no-repeat; color: red;">x</div>'
    stored = %q[<div style="background: url('img\(1\).png') no-repeat; color: red;">x</div>]

    expect(through_the_editor(content)).to eq(stored)
    expect(through_the_editor(stored)).to eq(stored)
  end

  # A backslash before a white-space character takes that character into the URL. The editor
  # trimmed the character and kept the backslash, which then took the closing quote.
  it 'keeps a white-space character after a backslash at the end of a URL with no quotes' do
    open_editor_as

    expect(through_the_editor('<div style="background:url(a\ ); color: red">x</div>'))
      .to eq(%q(<div style="background: url('a\ '); color: red;">x</div>))
    expect(through_the_editor('<div style="background: url(a\\\\ ); color: red;">x</div>'))
      .to eq(%q(<div style="background: url('a\\\\'); color: red;">x</div>))
  end

  # A CSS string can hold a quote after a backslash, and then the text "url(". That text is no URL.
  it 'returns a CSS string that holds an escaped quote and the text of a URL as written' do
    open_editor_as
    content = %q(<p style="font-family: 'A\'s url(y) font';">text</p>)

    expect(through_the_editor(content)).to eq(content)
  end

  # A URL with no quotes can hold an apostrophe after a backslash, and a comment can hold the text
  # of a URL. The editor put a second backslash before that apostrophe, and it put quotes into the
  # comment. TinyMCE then removed the declaration after the comment.
  it 'keeps an apostrophe after a backslash in a URL with no quotes, and a comment that holds a URL' do
    open_editor_as
    comment = '<p style="color: red; /* url(a;b) */ background: url(data:image/png;base64,AAAA);">b</p>'

    expect(through_the_editor(%q(<p style="background: url(O\'Brien.png);">a</p>)))
      .to eq(%q(<p style="background: url('O\'Brien.png');">a</p>))
    expect(through_the_editor(comment))
      .to eq(%q(<p style="color: red; /* url(a;b) */ background: url('data:image/png;base64,AAAA');">b</p>))
  end

  # A regular expression needed seconds to read such a value. The editor now reads each character
  # of a style value one time.
  it 'reads a long style value with many URL starts and no end in a short time' do
    open_editor_as

    millis = page.evaluate_script(<<~JS)
      (function () {
        var styles = tinymce.get('post_content').dom.styles, start = Date.now();
        styles.parse('background: ' + new Array(32001).join('url(a '));
        styles.parse('font-family: "' + new Array(32001).join('\\\\"'));
        return Date.now() - start;
      })()
    JS

    expect(millis).to be < 2000
  end

  it 'keeps a data: URL of a style attribute when the author changes the style of the element' do
    open_editor_as

    content = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent("<p style=\\"background-image: url('data:image/svg+xml,a');\\">text</p>");
        editor.focus();
        editor.selection.select(editor.getBody().firstChild, true);
        editor.execCommand('JustifyCenter');
        return editor.getContent();
      })()
    JS

    expect(content).to include("background-image: url('data:image/svg+xml,a');", 'text-align: center;')
  end

  it 'still removes a data: URL of a style attribute for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    content = through_the_editor(%q(<div style="background-image: url('data:image/svg+xml,a'); color: red;">a</div>))

    expect(content).to eq('<div style="color: red;">a</div>')
  end

  it 'keeps the markup that a script puts in at the caret' do
    open_editor_as

    content = page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>written</p>');
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.insertContent(markup);
        return editor.getContent();
      })(arguments[0])
    JS

    expect(content).to include('written', *kept)
  end

  # The editor of a trusted role keeps a base element and a meta refresh, and they act in the
  # document of the editor (intended). A base element changes the URLs of that document. A refresh
  # loads another page into the frame of the editor, and the editor still returns its content.
  it 'keeps a base element and a meta refresh, which act on the document of the editor' do
    open_editor_as
    content = '<p>text</p><base href="/other-path/" target="_top" />' \
              '<meta http-equiv="Refresh" content="1;url=/favicon.ico" /><meta content="x" itemprop="name" />'
    kept_elements = ['<base href="/other-path/" target="_top" />',
                     '<meta http-equiv="Refresh" content="1;url=/favicon.ico" />',
                     '<meta content="x" itemprop="name" />']
    frame_path = "document.getElementById('post_content_ifr').contentWindow.location.pathname"

    returned = through_the_editor(content)

    expect(returned).to include(*kept_elements)
    expect(page.evaluate_script("tinymce.get('post_content').getDoc().baseURI")).to end_with('/other-path/')
    wait_until { page.evaluate_script(frame_path) == '/favicon.ico' }
    expect(page.evaluate_script("tinymce.get('post_content').getContent()")).to include(*kept_elements)
  end

  it 'still removes a base element and a meta refresh for a role without post_content_unfiltered_html' do
    open_editor_as_writer

    content = through_the_editor('<p>text</p><base href="https://other.example/" />' \
                                 '<meta http-equiv="Refresh" content="1;url=/favicon.ico" />')

    expect(content).to include('<p>text</p>')
    expect(content).not_to match(/<base|<meta/i)
  end

  describe 'markup that goes in at a caret in an svg or math element' do
    let(:image) { '<img src="/favicon.ico">' }
    let(:line) { '<tspan x="5" dy="1.2em">' }
    let(:with_text) { '<svg><text x="5" y="15">ab</text></svg>' }
    # The ways of put_in. The paste plugin reads a paste in its paste listeners, then it inserts the result.
    # The way "clipboard" is the paste command, which does both. The way "paste" is that insert alone.
    let(:ways) { %w[insert paste clipboard set] }

    # The content after the markup goes in, and the content after a second save. The caret is in the
    # first text of the element that the selector finds, after the given count of characters. With
    # a length, the selection holds that count of characters after the caret. With a mark, a "|" goes
    # in at the caret after the markup.
    def put_in(content, selector, markup, how: 'insert', offset: 1, mark: false, length: 0)
      page.evaluate_script(<<~JS, content, selector, markup, how, offset, mark, length)
        (function (content, selector, markup, how, offset, mark, length) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.focus();
          var text = editor.getBody().querySelector(selector).firstChild, range = editor.dom.createRng();
          range.setStart(text, offset);
          range.setEnd(text, offset + length);
          editor.selection.setRng(range);
          if (how === 'set') editor.selection.setContent(markup);
          else if (how === 'paste') editor.execCommand('mceInsertContent', false, { content: markup, paste: true });
          else if (how === 'clipboard') editor.execCommand('mceInsertClipboardContent', false, { content: markup });
          else editor.insertContent(markup);
          if (mark) editor.insertContent('|');
          var first = editor.getContent().replace(/\\n/g, '');
          editor.setContent(first);
          return [first, editor.getContent().replace(/\\n/g, '')];
        })(arguments[0], arguments[1], arguments[2], arguments[3], arguments[4], arguments[5], arguments[6])
      JS
    end

    # The content after a script changes the text element in the document of the editor, and the
    # content after a second save. The script gets the editor and that element.
    def saved_after(content, script)
      page.evaluate_script(<<~JS, content)
        (function (content) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.focus();
          (#{script})(editor, editor.getBody().querySelector('text'));
          var first = editor.getContent().replace(/\\n/g, '');
          editor.setContent(first);
          return [first, editor.getContent().replace(/\\n/g, '')];
        })(arguments[0])
      JS
    end

    # The content after each use of a format command on the text "bc", then after an undo of a third
    # use. The last value is the text of the selection after the first use.
    def format_twice(content, command)
      page.evaluate_script(<<~JS, content, command)
        (function (content, command) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.undoManager.clear();
          editor.undoManager.add();
          editor.focus();
          var walker = editor.getDoc().createTreeWalker(editor.getBody(), NodeFilter.SHOW_TEXT), node;
          var range = editor.dom.createRng();
          while ((node = walker.nextNode())) {
            var at = node.data.indexOf('bc');
            if (at < 0) continue;
            range.setStart(node, at);
            range.setEnd(node, at + 2);
          }
          editor.selection.setRng(range);
          editor.execCommand(command);
          var first = editor.getContent(), selected = editor.selection.getRng().toString();
          editor.execCommand(command);
          var second = editor.getContent();
          editor.execCommand(command);
          editor.undoManager.undo();
          return [first, second, editor.getContent(), selected];
        })(arguments[0], arguments[1])
      JS
    end

    def text_element_of(content)
      content[%r{<text[^>]*>(.*)</text>}, 1]
    end

    it 'keeps an element of svg at the caret in a g element, for an insert, a paste and a set' do
      open_editor_as
      stored = '<p><svg><g>a<circle r="1"></circle><rect width="1"></rect>b</g></svg></p>'

      ways.each do |how|
        saves = put_in('<svg><g>ab</g></svg>', 'g', '<circle r="1"/><rect width="1"/>', how: how)

        expect(saves).to eq([stored, stored])
      end
    end

    # TinyMCE takes a link in a link as not valid, and then writes the paragraph of the caret again. Before,
    # the text after the caret left the svg element.
    it 'keeps the text after the caret in the svg element when a link goes in at a caret in a link of svg' do
      open_editor_as
      in_svg = '<p><svg><a href="#a">a</a><a href="#b">x</a><a href="#a">b</a></svg>cd</p>'
      in_text = '<p><svg><text><a href="#a">a</a><a href="#b">x</a><a href="#a">b</a></text></svg>cd</p>'

      ways.each do |how|
        expect(put_in('<p><svg><a href="#a">ab</a></svg>cd</p>', 'a', '<a href="#b">x</a>', how: how))
          .to eq([in_svg, in_svg])
        expect(put_in('<p><svg><text><a href="#a">ab</a></text></svg>cd</p>', 'a', '<a href="#b">x</a>', how: how))
          .to eq([in_text, in_text])
      end
    end

    # A browser reads a paste before the paste filter. At such a caret, it reads the paste with the rules
    # of the element at the caret, as it reads an insert.
    it 'ends an element at a "/" in a paste at a caret in a text or mrow element, as in an insert' do
      open_editor_as
      in_text = '<p><svg><text>a<tspan x="1"></tspan>yzb</text></svg></p>'
      in_row = '<p><math><mrow>a<mi></mi><mo>+</mo>b</mrow></math></p>'

      ways.each do |how|
        expect(put_in('<svg><text>ab</text></svg>', 'text', '<tspan x="1"/>yz', how: how)).to eq([in_text] * 2)
        expect(put_in('<math><mrow>ab</mrow></math>', 'mrow', '<mi/><mo>+</mo>', how: how)).to eq([in_row] * 2)
      end
    end

    it 'puts an element of HTML after the svg element, which keeps the content after the caret' do
      open_editor_as
      stored = '<p><svg><g>a<circle r="2"></circle>b<circle r="1"></circle></g></svg><strong>bold</strong>|</p>'

      ways.each do |how|
        saves = put_in('<svg><g>ab<circle r="1"/></g></svg>', 'g', '<circle r="2"/><b>bold</b>', how: how, mark: true)

        expect(saves).to eq([stored, stored])
      end
    end

    it 'puts a paragraph after the svg element for a caret in a g element' do
      open_editor_as

      saves = put_in('<svg><g>ab</g></svg>', 'g', '<p>para</p>', mark: true)

      expect(saves).to eq(['<p><svg><g>ab</g></svg></p><p>para|</p>'] * 2)
    end

    # The Delete command of a browser changes nothing in a g element. With content after the svg element, it
    # also reports no failure.
    it 'replaces selected text in a g element when an element of HTML goes in' do
      open_editor_as
      stored = '<p><svg><g>ad</g></svg><strong>x</strong></p>'
      followed = '<p><svg><g>abcd</g></svg></p><p>ij</p>'

      ways.each do |how|
        expect(put_in('<svg><g>abcd</g></svg>', 'g', '<b>x</b>', how: how, length: 2)).to eq([stored, stored])
        expect(put_in(followed, 'g', '<b>x</b>', how: how, length: 2)).to eq(["#{stored}<p>ij</p>"] * 2)
        expect(put_in(followed, 'g', '<circle r="2"/>', how: how, length: 2))
          .to eq(['<p><svg><g>a<circle r="2"></circle>d</g></svg></p><p>ij</p>'] * 2)
      end
    end

    # The selection goes with its range, so the caret stays in the text element. The Delete command of a
    # browser put the caret into the next paragraph.
    it 'puts markup that replaces the whole text of an svg label into that label' do
      open_editor_as
      content = '<svg><text x="5" y="15">label</text></svg><p>z</p>'
      label = '<p><svg><text x="5" y="15">%s</text></svg></p><p>z</p>'

      bold = put_in(content, 'text', '<b>new</b>', offset: 0, length: 5)
      lines = put_in(content, 'text', 'new<br>label', offset: 0, length: 5)
      plain = put_in(content, 'text', 'new', offset: 0, length: 5)
      part = put_in(content, 'text', '<b>new</b>', length: 2)

      expect(bold).to eq([format(label, '<tspan font-weight="bold">new</tspan>')] * 2)
      expect(lines).to eq([format(label, "new#{line}label</tspan>")] * 2)
      expect(plain).to eq([format(label, 'new')] * 2)
      expect(text_element_of(part.first)).to eq('l<tspan font-weight="bold">new</tspan>el')
    end

    # The content after it is the content of the editor. The selection goes from the text of an svg label to
    # the given place in the paragraph after it.
    def over_selection(markup, how, offset, end_offset)
      page.evaluate_script(<<~JS, markup, how, offset, end_offset)
        (function (markup, how, offset, endOffset) {
          var editor = tinymce.get('post_content');
          editor.setContent('<svg><text x="5" y="15">abcd</text></svg><p>second</p><p>third</p>');
          editor.focus();
          var range = editor.dom.createRng();
          range.setStart(editor.getBody().querySelector('text').firstChild, offset);
          range.setEnd(editor.getBody().querySelectorAll('p')[1].firstChild, endOffset);
          editor.selection.setRng(range);
          if (how === 'set') editor.selection.setContent(markup);
          else editor.execCommand('mceInsertContent', false, how === 'paste' ? { content: markup, paste: true } : markup);
          return editor.getContent().replace(/\\n/g, '');
        })(arguments[0], arguments[1], arguments[2], arguments[3])
      JS
    end

    # The Delete command of a browser removed the rest of that paragraph too.
    it 'puts markup at the start of a selection from an svg label into a paragraph, and keeps the text after it' do
      open_editor_as
      text = '<p><svg><text x="5" y="15">ab%s</text></svg>%s</p><p>ond</p><p>third</p>'

      pasted = over_selection("k#{image}m", 'paste', 2, 3)
      styled = over_selection('<style>a<!--b</style>c', 'insert', 2, 3)

      expect(pasted).to eq(format(text, 'km', '<img src="/favicon.ico" />'))
      expect(styled).to eq(format(text, '<style>a<!--b</style>c--></style>', ''))
    end

    # The Delete command of a browser removed that whole paragraph. A set put a tspan element into a paragraph.
    it 'keeps the next paragraph when the selection ends at its start, for an insert, a paste and a set' do
      open_editor_as
      stored = '<p><svg><text x="5" y="15">a<tspan font-weight="bold">X</tspan></text></svg></p>' \
               '<p>second</p><p>third</p>'

      %w[insert paste set].each { |how| expect(over_selection('<b>X</b>', how, 1, 0)).to eq(stored) }
    end

    # A double click selects a word. The Delete command of a browser then also removes a space beside that word.
    it 'keeps the spaces beside a double-clicked word of an svg label that markup replaces' do
      open_editor_as
      page.execute_script(<<~JS)
        tinymce.get('post_content').setContent('<svg width="300" height="60"><text x="10" y="30">one two one</text></svg>');
      JS

      # The first click gives the frame of the editor the focus.
      within_frame('post_content_ifr') do
        find('text').click
        find('text').double_click
      end
      stored = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content');
          editor.insertContent('<b>X</b>');
          return editor.getContent();
        })()
      JS

      expect(text_element_of(stored)).to eq('one <tspan font-weight="bold">X</tspan> one')
    end

    it 'keeps the first empty line of a pre element and the text of a noscript element that go after the svg element' do
      open_editor_as

      lines = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content');
          editor.setContent('<svg><g>ab</g></svg>');
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector('g').firstChild, 1);
          editor.insertContent('<pre>\\n\\nx</pre>');
          var first = editor.getContent();
          editor.setContent(first);
          return [first, editor.getContent()];
        })()
      JS
      hidden = put_in('<svg><g>ab</g></svg>', 'g', '<div><noscript><b>a</noscript></div>')

      expect(lines).to eq(["<p><svg><g>ab</g></svg></p>\n<pre>\n\nx</pre>"] * 2)
      expect(hidden).to eq(['<p><svg><g>ab</g></svg></p><div><noscript><b>a</noscript></div>'] * 2)
    end

    it 'makes one undo level and one change event of markup that goes in as two parts' do
      open_editor_as

      after, undone, changes = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content'), changes = 0, count = function () { changes++; };
          editor.setContent('<svg><g>ab</g></svg>');
          editor.undoManager.clear();
          editor.undoManager.add();
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector('g').firstChild, 1);
          editor.on('change', count);
          editor.insertContent('<circle r="2"/><b>bold</b>');
          editor.off('change', count);
          var after = editor.getContent();
          editor.undoManager.undo();
          return [after, editor.getContent(), changes];
        })()
      JS

      expect(after).to eq('<p><svg><g>a<circle r="2"></circle>b</g></svg><strong>bold</strong></p>')
      expect([undone, changes]).to eq(['<p><svg><g>ab</g></svg></p>', 1])
    end

    # TinyMCE writes the paragraph again for an insert with a block. The content after the caret then left
    # the svg or math element.
    it 'keeps the content after the caret in the svg or math element when the markup holds a block' do
      open_editor_as
      content = '<svg><g>ab<circle r="1"/></g></svg>'
      rest = 'b<circle r="1"></circle></g></svg></p>'

      in_svg = put_in(content, 'g', '<foreignObject><div>x</div></foreignObject>')
      section = put_in(content, 'g', '<section>x</section>')
      in_math = put_in('<math><mrow>ab</mrow></math>', 'mrow', '<mtext><div>x</div></mtext>')

      expect(in_svg).to eq(["<p><svg><g>a<foreignobject><div>x</div></foreignobject>#{rest}"] * 2)
      expect(section).to eq(["<p><svg><g>a<section>x</section>#{rest}"] * 2)
      expect(in_math).to eq(['<p><math><mrow>a<mtext><div>x</div></mtext>b</mrow></math></p>'] * 2)
    end

    # At a caret in a g element, a plaintext element is an element of svg, which an end tag ends. In an element of
    # HTML that goes after the svg element, no tag ends it.
    it 'keeps a plaintext element of svg at a caret in a g element, and stores one of HTML in a pre element' do
      open_editor_as
      content = '<svg><g>ab<circle r="1"/></g></svg>'
      drawing = '<p><svg><g>ab<circle r="1"></circle></g></svg></p>'

      of_svg = put_in(content, 'g', '<plaintext>abc</plaintext>')
      of_html = put_in(content, 'g', '<div><plaintext>abc')

      expect(of_svg).to eq(['<p><svg><g>a<plaintext>abc</plaintext>b<circle r="1"></circle></g></svg></p>'] * 2)
      expect(of_html).to eq(["#{drawing}<div><pre>abc</pre></div>"] * 2)
    end

    it 'keeps an element of MathML at the caret in an mrow element, with an element of HTML after the math element' do
      open_editor_as

      saves = put_in('<math><mrow>ab</mrow></math>', 'mrow', '<mn>1</mn><b>x</b>', mark: true)

      expect(saves).to eq(['<p><math><mrow>a<mn>1</mn>b</mrow></math><strong>x</strong>|</p>'] * 2)
    end

    it 'keeps an element of HTML at a caret in an element that holds HTML' do
      open_editor_as

      in_svg = put_in('<svg><foreignObject>ab</foreignObject></svg>', 'foreignObject', '<b>bold</b>')
      in_math = put_in('<math><mi>ab</mi></math>', 'mi', '<b>x</b>')

      expect(in_svg).to eq(['<p><svg><foreignobject>a<strong>bold</strong>b</foreignobject></svg></p>'] * 2)
      expect(in_math).to eq(['<p><math><mi>a<strong>x</strong>b</mi></math></p>'] * 2)
    end

    it 'changes no result at a caret in a p element' do
      open_editor_as
      stored = '<p>a<strong>x</strong><br />y</p><p>k</p><p><img src="/favicon.ico" />b</p>'

      expect(put_in('<p>ab</p>', 'p', "<b>x</b><br>y<p>k</p>#{image}")).to eq([stored, stored])
    end

    it 'changes no result for a role without post_content_unfiltered_html' do
      open_editor_as_writer
      stored = '<p>a<strong>x</strong><br />y</p><p>k</p><p><img src="/favicon.ico" />b</p>'

      expect(put_in('<p>ab</p>', 'p', "<b>x</b><br>y<p>k</p>#{image}")).to eq([stored, stored])
      expect(through_the_editor('<p>a</p><svg><text>b<strong>c</strong></text></svg>')).not_to include('<svg', '<tspan')
    end

    it 'stores a formatting element as a tspan element in a text element, for an insert, a paste and a set' do
      open_editor_as
      stored = '<p><svg><text>a<tspan font-weight="bold">x</tspan>b</text></svg></p>'

      ways.each do |how|
        expect(put_in('<svg><text>ab</text></svg>', 'text', '<b>x</b>', how: how)).to eq([stored, stored])
      end
    end

    it 'stores each formatting element with its attributes, also in another formatting element' do
      open_editor_as
      markup = '<b>x<i>y</i></b><u>u</u><s>s</s><span class="k" style="fill: red;">t</span><em>e</em><strike>d</strike>'
      text = 'a<tspan font-weight="bold">x<tspan font-style="italic">y</tspan></tspan>' \
             '<tspan text-decoration="underline">u</tspan><tspan text-decoration="line-through">s</tspan>' \
             '<tspan class="k" style="fill: red;">t</tspan><tspan font-style="italic">e</tspan>' \
             '<tspan text-decoration="line-through">d</tspan>b'

      first, second = put_in('<svg><text>ab</text></svg>', 'text', markup)
      given = put_in('<svg><text>ab</text></svg>', 'text', '<b font-weight="900">x</b>').first

      expect(text_element_of(first)).to eq(text)
      expect(second).to eq(first)
      expect(text_element_of(given)).to eq('a<tspan font-weight="900">x</tspan>b')
    end

    it 'stores a formatting element in a tspan element at a caret in a tspan element' do
      open_editor_as

      first, second = put_in('<svg><text>a<tspan dy="2">cd</tspan>b</text></svg>', 'tspan', '<b>x</b>')

      expect(text_element_of(first)).to eq('a<tspan dy="2">c<tspan font-weight="bold">x</tspan>d</tspan>b')
      expect(second).to eq(first)
    end

    it 'puts a formatting element that holds text with no form after the svg element' do
      open_editor_as

      saves = put_in('<svg><text>ab</text></svg>', 'text', '<b>H<sub>2</sub>O</b>')

      expect(saves).to eq(['<p><svg><text>ab</text></svg><strong>H<sub>2</sub>O</strong></p>'] * 2)
    end

    it 'gives a tspan element for each format button, and takes the format away at a second use' do
      open_editor_as
      content = '<p><svg><text>abcd</text></svg></p>'
      formats = { 'Bold' => 'font-weight="bold"', 'Italic' => 'font-style="italic"',
                  'Underline' => 'style="text-decoration: underline;"',
                  'Strikethrough' => 'style="text-decoration: line-through;"' }

      formats.each do |command, attribute|
        first, second, undone, selected = format_twice(content, command)

        expect(first).to eq("<p><svg><text>a<tspan #{attribute}>bc</tspan>d</text></svg></p>")
        expect([second, undone, selected]).to eq([content, content, 'bc'])
      end
    end

    it 'puts a second format into a tspan element, and stores no formatting element of HTML' do
      open_editor_as

      content = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content');
          editor.setContent('<svg><text>abcd</text></svg>');
          editor.focus();
          var text = editor.getBody().querySelector('text').firstChild, range = editor.dom.createRng();
          range.setStart(text, 1);
          range.setEnd(text, 3);
          editor.selection.setRng(range);
          editor.execCommand('Bold');
          editor.execCommand('Italic');
          return editor.getContent();
        })()
      JS

      expect(text_element_of(content))
        .to eq('a<tspan font-weight="bold"><tspan font-style="italic">bc</tspan></tspan>d')
    end

    it 'takes the format of a stored tspan element away with the Bold command' do
      open_editor_as
      content = '<p><svg><text>a<tspan font-weight="bold">bc</tspan>d</text></svg></p>'

      first, second = format_twice(content, 'Bold')

      expect(first).to eq('<p><svg><text>abcd</text></svg></p>')
      expect(second).to eq(content)
    end

    it 'takes a format in the style attribute of a tspan element away with the Bold and Italic commands' do
      open_editor_as

      { 'Bold' => %w[font-weight bold], 'Italic' => %w[font-style italic] }.each do |command, (name, value)|
        content = "<p><svg><text>a<tspan style=\"#{name}: #{value};\">bc</tspan>d</text></svg></p>"

        first, second = format_twice(content, command)

        expect(first).to eq('<p><svg><text>abcd</text></svg></p>')
        expect(second).to eq("<p><svg><text>a<tspan #{name}=\"#{value}\">bc</tspan>d</text></svg></p>")
      end
    end

    # TinyMCE splits the tspan element, and each part gets a copy of its attributes. A page draws each part at
    # the position of its x and dy attributes.
    it 'keeps the position of a tspan element only on its first part when a format command splits it' do
      open_editor_as
      content = '<p><svg><text x="5" y="15">a<tspan x="5" dy="1.2em" font-weight="bold">xbcy</tspan></text></svg></p>'
      first_part = '<tspan x="5" dy="1.2em" font-weight="bold">x</tspan>'
      last_part = '<tspan font-weight="bold">y</tspan>'

      first, second, _undone, selected = format_twice(content, 'Bold')

      expect(text_element_of(first)).to eq("a#{first_part}bc#{last_part}")
      expect(text_element_of(second)).to eq("a#{first_part}<tspan font-weight=\"bold\">bc</tspan>#{last_part}")
      expect(selected).to eq('bc')
    end

    # The rotate attribute turns each character. A page gives the whole text of an element its textLength.
    it 'keeps the rotate attribute on each part of a split tspan element, and the textLength attribute on none' do
      open_editor_as
      turned = '<p><svg><text><tspan x="0" y="20" font-weight="bold" rotate="30">abcd</tspan></text></svg></p>'
      long = '<p><svg><text x="0" y="20"><tspan textLength="300" font-weight="bold">abcdef</tspan></text></svg></p>'

      expect(text_element_of(format_twice(turned, 'Bold').first))
        .to eq('<tspan x="0" y="20" font-weight="bold" rotate="30">a</tspan><tspan rotate="30">bc</tspan>' \
               '<tspan font-weight="bold" rotate="30">d</tspan>')
      expect(text_element_of(format_twice(long, 'Bold').first))
        .to eq('<tspan font-weight="bold">a</tspan>bc<tspan font-weight="bold">def</tspan>')
    end

    it 'takes each format of a tspan element away with the Clear formatting command' do
      open_editor_as

      %w[Bold Italic Underline Strikethrough].each do |command|
        made, cleared = page.evaluate_script(<<~JS, command)
          (function (command) {
            var editor = tinymce.get('post_content');
            editor.setContent('<svg><text>abcd</text></svg>');
            editor.focus();
            var text = editor.getBody().querySelector('text'), range = editor.dom.createRng();
            range.setStart(text.firstChild, 1);
            range.setEnd(text.firstChild, 3);
            editor.selection.setRng(range);
            editor.execCommand(command);
            var made = editor.getContent();
            editor.selection.select(text, true);
            editor.execCommand('RemoveFormat');
            return [made, editor.getContent()];
          })(arguments[0])
        JS

        expect(made).to include('<tspan ')
        expect(cleared).to eq('<p><svg><text>abcd</text></svg></p>')
      end
    end

    # The content after each step of a script, with the text "bc" selected in the first text that holds it.
    # Each step gets the editor.
    def after_steps(content, steps)
      page.evaluate_script(<<~JS, content)
        (function (content) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.focus();
          var walker = editor.getDoc().createTreeWalker(editor.getBody(), NodeFilter.SHOW_TEXT), node;
          var range = editor.dom.createRng();
          while ((node = walker.nextNode())) {
            var at = node.data.indexOf('bc');
            if (at < 0) continue;
            range.setStart(node, at);
            range.setEnd(node, at + 2);
            break;
          }
          editor.selection.setRng(range);
          return [#{steps.join(', ')}].map(function (step) {
            step(editor);
            return editor.getContent();
          });
        })(arguments[0])
      JS
    end

    # svg draws the fill of a text, and not its CSS colour.
    it 'stores the colour of the Text color command as the fill of a tspan element, which a page draws' do
      open_editor_as
      content = '<p><svg><text>abcd</text></svg></p>'
      command = "function (editor) { editor.execCommand('ForeColor', false, '#FF0000'); }"

      first, second = after_steps(content, [command, command])
      drawn = page.evaluate_script(<<~JS, first)
        (function (content) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          return editor.getWin().getComputedStyle(editor.getBody().querySelector('tspan')).fill;
        })(arguments[0])
      JS

      expect(text_element_of(first)).to eq('a<tspan style="fill: #ff0000;">bc</tspan>d')
      expect([second, drawn]).to eq([content, 'rgb(255, 0, 0)'])
    end

    it 'adds no element for a second use of one text colour, and takes the colour away with no colour' do
      open_editor_as
      apply = "function (editor) { editor.formatter.apply('forecolor', { value: '#ff0000' }); }"
      remove = "function (editor) { editor.formatter.remove('forecolor', { value: null }, null, true); }"

      coloured, again, plain = after_steps('<svg><text>abcd</text></svg>', [apply, apply, remove])

      expect(text_element_of(coloured)).to eq('a<tspan style="fill: #ff0000;">bc</tspan>d')
      expect([again, plain]).to eq([coloured, '<p><svg><text>abcd</text></svg></p>'])
    end

    it 'changes the text colour of a part of a stored tspan element only' do
      open_editor_as
      red = '<tspan style="fill: #ff0000;">'
      content = "<svg><text>a#{red}bcde</tspan>f</text></svg>"
      blue = "function (editor) { editor.formatter.apply('forecolor', { value: '#0000ff' }); }"
      remove = "function (editor) { editor.formatter.remove('forecolor', { value: null }, null, true); }"

      other = after_steps(content, [blue]).first
      plain = after_steps(content, [remove]).first

      expect(text_element_of(other)).to eq("a#{red}<tspan style=\"fill: #0000ff;\">bc</tspan>de</tspan>f")
      expect(text_element_of(plain)).to eq("abc#{red}de</tspan>f")
    end

    # The content after two uses of a format with a value, on the text "bc".
    def after_two_values(content, name, first, second)
      steps = [first, second].map do |value|
        "function (editor) { editor.formatter.apply('#{name}', { value: '#{value}' }); }"
      end
      text_element_of(after_steps(content, steps).last)
    end

    # TinyMCE merges a second span element with the first one, but it cannot merge one with a tspan element.
    it 'keeps one tspan element when a second colour or size goes on the same words' do
      open_editor_as
      content = '<svg><text>abcd</text></svg>'
      in_bold = '<svg><text>a<tspan font-weight="bold">bc</tspan>d</text></svg>'

      { 'forecolor' => ['#ff0000', '#0000ff', 'fill: #0000ff;'], 'fontsize' => ['12pt', '18pt', 'font-size: 18pt;'],
        'hilitecolor' => ['#ffff00', '#00ff00', 'background-color: #00ff00;'] }.each do |name, (first, second, style)|
        expect(after_two_values(content, name, first, second)).to eq("a<tspan style=\"#{style}\">bc</tspan>d")
      end
      expect(after_two_values(in_bold, 'forecolor', '#ff0000', '#0000ff'))
        .to eq('a<tspan font-weight="bold"><tspan style="fill: #0000ff;">bc</tspan></tspan>d')
    end

    # At a collapsed caret, TinyMCE holds the colour in its caret element, and an insert takes it from there.
    it 'stores the colour of markup that goes in at a caret after the Text color command as a fill' do
      open_editor_as

      stored = page.evaluate_script(<<~JS)
        (function () {
          var editor = tinymce.get('post_content');
          editor.setContent('<svg><text>abcd</text></svg>');
          editor.focus();
          editor.selection.setCursorLocation(editor.getBody().querySelector('text').firstChild, 4);
          editor.execCommand('ForeColor', false, '#ff0000');
          editor.insertContent('X');
          return editor.getContent();
        })()
      JS

      expect(text_element_of(stored)).to eq('abcd<tspan style="fill: #ff0000;">X</tspan>')
    end

    # The link button makes an a element of HTML, and a browser draws no such element in svg text. Before, a
    # colour over that link stayed in elements of HTML, and the editor drew no text.
    it 'makes an a element of svg of a link that the link button puts into an svg text element' do
      open_editor_as
      link = "function (editor) { editor.execCommand('mceInsertLink', false, { href: '/x' }); }"
      colour = "function (editor) { editor.selection.select(editor.getBody().querySelector('text'), true); " \
               "editor.execCommand('ForeColor', false, '#ff0000'); }"

      linked, coloured = after_steps('<svg><text>abcd</text></svg>', [link, colour])
      space = page.evaluate_script("tinymce.get('post_content').getBody().querySelector('text a').namespaceURI")

      expect(text_element_of(linked)).to eq('a<a href="/x">bc</a>d')
      expect(text_element_of(coloured)).to eq('<tspan style="fill: #ff0000;">a<a href="/x">bc</a>d</tspan>')
      expect(space).to eq('http://www.w3.org/2000/svg')
    end

    # Select all and Bold put a strong element around the title element of an icon. A page ends the svg
    # element at that tag, so the next load emptied the svg element.
    it 'puts no formatting element into an svg element that holds no text, for a format over all the content' do
      open_editor_as
      icon = '<p><svg width="10" height="10"><title>Logo</title><path d="M0 0h10v10z"></path></svg></p>'

      bold, coloured = page.evaluate_script(<<~JS, "<p>Intro</p>#{icon}")
        (function (content) {
          var editor = tinymce.get('post_content');
          editor.setContent(content);
          editor.focus();
          editor.execCommand('SelectAll');
          editor.execCommand('Bold');
          var first = editor.getContent();
          editor.execCommand('SelectAll');
          editor.execCommand('ForeColor', false, '#ff0000');
          return [first, editor.getContent()];
        })(arguments[0])
      JS

      expect(bold).to eq("<p><strong>Intro</strong></p>\n#{icon}")
      expect(coloured).to eq("<p><span style=\"color: #ff0000;\"><strong>Intro</strong></span></p>\n#{icon}")
    end

    # A script can put a span element with a colour into the text. The editor stores its attributes as written.
    it 'keeps the colour of a span element of a script as written after a Text color command' do
      open_editor_as
      script = <<~JS
        function (editor) {
          var span = editor.getDoc().createElement('span');
          span.setAttribute('style', 'color: green');
          span.textContent = 'old';
          editor.getBody().querySelector('text').appendChild(span);
          editor.formatter.apply('forecolor', { value: '#ff0000' });
        }
      JS

      content = after_steps('<svg><text>abcd</text></svg>', [script]).first

      expect(text_element_of(content))
        .to eq('a<tspan style="fill: #ff0000;">bc</tspan>d<tspan style="color: green;">old</tspan>')
    end

    # svg has no form for the background colour of a text.
    it 'stores the colour of the Background color command as written, and takes it away with no colour' do
      open_editor_as
      command = "function (editor) { editor.execCommand('HiliteColor', false, '#ffff00'); }"
      remove = "function (editor) { editor.formatter.remove('hilitecolor', { value: null }, null, true); }"

      coloured, plain = after_steps('<svg><text>abcd</text></svg>', [command, remove])

      expect(text_element_of(coloured)).to eq('a<tspan style="background-color: #ffff00;">bc</tspan>d')
      expect(plain).to eq('<p><svg><text>abcd</text></svg></p>')
    end

    # TinyMCE holds the format of a collapsed caret in an element of its own. Markup that goes in at that
    # caret goes into that element.
    it 'stores a tspan element for text that goes in after a format command at a collapsed caret' do
      open_editor_as
      script = <<~JS
        function (editor, text) {
          editor.selection.setCursorLocation(text.firstChild, 2);
          editor.execCommand('Bold');
          editor.insertContent('kk');
        }
      JS

      first, second = saved_after('<svg><text x="5" y="15">ab</text></svg>', script)

      expect(text_element_of(first)).to eq('ab<tspan font-weight="bold">kk</tspan>')
      expect(second).to eq(first)
    end

    it 'gives the text of an svg link in a text element the forms of svg' do
      open_editor_as
      link = '<svg><text x="5" y="15"><a href="/x">link</a> more</text></svg>'

      bold = put_in(link, 'a', '<b>new</b>')
      broken = put_in(link, 'a', 'k<br>m')
      first, second = format_twice('<p><svg><text><a href="/x">abcd</a></text></svg></p>', 'Bold')

      expect(text_element_of(bold.first)).to eq('<a href="/x">l<tspan font-weight="bold">new</tspan>ink</a> more')
      expect(text_element_of(broken.first)).to eq("<a href=\"/x\">lk#{line}m</tspan>ink</a> more")
      expect([bold.last, broken.last]).to eq([bold.first, broken.first])
      expect(text_element_of(first)).to eq('<a href="/x">a<tspan font-weight="bold">bc</tspan>d</a>')
      expect(second).to eq('<p><svg><text><a href="/x">abcd</a></text></svg></p>')
    end

    # A browser reads an attribute whose name starts with "=". setAttribute refuses such a name.
    it 'stores a formatting element whose attribute name starts with "="' do
      open_editor_as

      first, second = put_in('<svg><text>ab</text></svg>', 'text', '<b =x>bold</b>')

      expect(text_element_of(first)).to eq('a<tspan =x="" font-weight="bold">bold</tspan>b')
      expect(second).to eq(first)
    end

    # TinyMCE makes a span element of a strike element and of a font element, after the save step of Camaleon.
    # A page moves a font element with a color attribute out of an svg element.
    it 'gives a strike element its form at a save, and puts a font element with a colour after the svg element' do
      open_editor_as
      script = "function (editor, text) { text.innerHTML = 'a<strike>b</strike>c<font color=\"#ff0000\">d</font>e'; }"

      first, second = saved_after('<svg><text x="5" y="15">abcd</text></svg>', script)

      expect(first).to eq('<p><svg><text x="5" y="15">a<tspan text-decoration="line-through">b</tspan>ce</text></svg>' \
                          '<span style="color: #ff0000;">d</span></p>')
      expect(second).to eq(first)
    end

    it 'stores the content after a br element as a line, for an insert, a paste and a set' do
      open_editor_as
      stored = "<p><svg><text x=\"5\" y=\"15\">ak#{line}m</tspan>b</text></svg></p>"

      ways.each do |how|
        expect(put_in(with_text, 'text', 'k<br>m', how: how)).to eq([stored, stored])
      end
    end

    it 'stores a line for each br element, also in a formatting element' do
      open_editor_as

      two = put_in(with_text, 'text', 'l1<br>l2<br>l3')
      in_bold = put_in(with_text, 'text', '<b>p<br>q</b>r')

      expect(text_element_of(two.first)).to eq("al1#{line}l2</tspan>#{line}l3</tspan>b")
      expect(text_element_of(in_bold.first)).to eq("a<tspan font-weight=\"bold\">p#{line}q</tspan></tspan>rb")
      expect([two.last, in_bold.last]).to eq([two.first, in_bold.first])
    end

    it 'takes the x value of a line from the nearest svg text element that has one' do
      open_editor_as

      first, second = put_in('<svg><text x="5" y="15">a<tspan x="40">cd</tspan>b</text></svg>', 'tspan', 'k<br>m')

      expect(text_element_of(first)).to eq('a<tspan x="40">ck<tspan x="40" dy="1.2em">m</tspan>d</tspan>b')
      expect(second).to eq(first)
    end

    # The first line of a text element with no x attribute starts at 0, also in an element with an x attribute.
    it 'takes no x value of a line from an element around the text element' do
      open_editor_as
      script = "function (editor, text) { text.innerHTML = 'a<br>b'; }"

      inserted = put_in('<svg><svg x="40"><text>ab</text></svg></svg>', 'text', 'k<br>m')
      saved = saved_after('<svg><g x="40"><text>ab</text></g></svg>', script)

      expect(text_element_of(inserted.first)).to eq('ak<tspan x="0" dy="1.2em">m</tspan>b')
      expect(text_element_of(saved.first)).to eq('a<tspan x="0" dy="1.2em">b</tspan>')
      expect([inserted.last, saved.last]).to eq([inserted.first, saved.first])
    end

    it 'starts the line of a br element at the end of a formatting element after that element' do
      open_editor_as
      bold = '<tspan font-weight="bold">'
      stored = "<p><svg><text x=\"5\" y=\"15\">a#{bold}one</tspan>#{line}two</tspan>b</text></svg></p>"
      script = <<~JS
        function (editor, text) {
          editor.selection.setCursorLocation(text.querySelector('tspan').firstChild, 3);
          editor.execCommand('InsertLineBreak');
        }
      JS

      ways.each do |how|
        expect(put_in(with_text, 'text', '<b>one<br></b>two', how: how)).to eq([stored, stored])
      end
      in_bold = put_in(with_text, 'text', '<b><p>k</p></b>')
      key = saved_after('<svg><text x="5" y="15"><tspan font-weight="bold">one</tspan> two</text></svg>', script)

      expect(text_element_of(in_bold.first)).to eq("a#{bold}#{line}k</tspan></tspan>#{line}b</tspan>")
      expect(text_element_of(key.first)).to eq("#{bold}one</tspan>#{line} two</tspan>")
      expect([in_bold.last, key.last]).to eq([in_bold.first, key.first])
    end

    it 'keeps the attributes of a p, div or br element on the tspan element of its line' do
      open_editor_as
      script = "function (editor, text) { text.innerHTML = 'ab<div id=\"d1\">c</div>d<br class=\"z\">e'; }"

      between = put_in(with_text, 'text', '<p class="k" style="fill: red;">k</p>')
      before_all = put_in(with_text, 'text', '<p class="k">k</p>', offset: 0)
      broken = put_in(with_text, 'text', 'k<br class="z">m')
      saved = saved_after('<svg><text x="5" y="15">abcd</text></svg>', script)

      expect(text_element_of(between.first))
        .to eq("a#{line}<tspan class=\"k\" style=\"fill: red;\">k</tspan></tspan>#{line}b</tspan>")
      expect(text_element_of(before_all.first)).to eq("<tspan class=\"k\">k</tspan>#{line}ab</tspan>")
      expect(text_element_of(broken.first)).to eq('ak<tspan class="z" x="5" dy="1.2em">m</tspan>b')
      expect(text_element_of(saved.first))
        .to eq("ab#{line}<tspan id=\"d1\">c</tspan></tspan>#{line}d</tspan>" \
               '<tspan class="z" x="5" dy="1.2em">e</tspan>')
      expect([between.last, before_all.last, broken.last, saved.last])
        .to eq([between.first, before_all.first, broken.first, saved.first])
    end

    # The editor puts a mark after a br element with an attribute. That mark and a comment are no content.
    it 'stores no empty tspan element for a last br element with an attribute, or with a comment after it' do
      open_editor_as
      content = '<svg><text x="5" y="15">abcd</text></svg>'

      with_attribute = saved_after(content, "function (editor, text) { text.innerHTML = 'abc<br class=\"x\">'; }")
      with_comment = saved_after(content, "function (editor, text) { text.innerHTML = 'abc<br><!--note-->'; }")

      expect(with_attribute).to eq(['<p><svg><text x="5" y="15">abc</text></svg></p>'] * 2)
      expect(with_comment).to eq(['<p><svg><text x="5" y="15">abc<!--note--></text></svg></p>'] * 2)
    end

    it 'makes a line of the text after the caret for a last br element, and removes one with no content after it' do
      open_editor_as

      before_text = put_in(with_text, 'text', 'k<br>')
      at_the_end = put_in(with_text, 'text', 'k<br>', offset: 2)

      expect(text_element_of(before_text.first)).to eq("ak#{line}b</tspan>")
      expect(text_element_of(at_the_end.first)).to eq('abk')
      expect([before_text.last, at_the_end.last]).to eq([before_text.first, at_the_end.first])
    end

    it 'stores the line break of the Shift and Enter keys as a line at a save' do
      open_editor_as
      script = <<~JS
        function (editor, text) {
          editor.selection.setCursorLocation(text.firstChild, 2);
          editor.execCommand('InsertLineBreak');
        }
      JS

      first, second = saved_after('<svg><text x="5" y="15">abcd</text></svg>', script)

      expect(text_element_of(first)).to eq("ab#{line}cd</tspan>")
      expect(second).to eq(first)
    end

    it 'gives an element that a script puts into a text element its form at a save' do
      open_editor_as
      content = '<svg><text x="5" y="15">abcd</text></svg>'
      appended = "function (editor, text) { var bold = editor.getDoc().createElement('strong'); " \
                 "bold.textContent = 'X'; text.appendChild(bold); }"
      written = "function (editor, text) { text.innerHTML = 'a<b>X<i>Y</i></b>c<br>d<br>'; }"

      first, second = saved_after(content, appended)
      formats = saved_after(content, written)

      expect(text_element_of(first)).to eq('abcd<tspan font-weight="bold">X</tspan>')
      expect(text_element_of(formats.first))
        .to eq("a<tspan font-weight=\"bold\">X<tspan font-style=\"italic\">Y</tspan></tspan>c#{line}d</tspan>")
      expect([second, formats.last]).to eq([first, formats.first])
    end

    it 'stores a p element as a line, and starts a line for the text after it' do
      open_editor_as

      between = put_in(with_text, 'text', '<p>k</p>')
      two = put_in(with_text, 'text', '<p>k</p><p>m</p>')
      in_div = put_in(with_text, 'text', '<div>k<b>m</b></div>')

      expect(text_element_of(between.first)).to eq("a#{line}k</tspan>#{line}b</tspan>")
      expect(text_element_of(two.first)).to eq("a#{line}k</tspan>#{line}m</tspan>#{line}b</tspan>")
      expect(text_element_of(in_div.first))
        .to eq("a#{line}k<tspan font-weight=\"bold\">m</tspan></tspan>#{line}b</tspan>")
      expect([between.last, two.last, in_div.last]).to eq([between.first, two.first, in_div.first])
    end

    it 'gives the content of a p element no new line when no text is before it' do
      open_editor_as

      first, second = put_in(with_text, 'text', '<p>k</p>', offset: 0)

      expect(text_element_of(first)).to eq("k#{line}ab</tspan>")
      expect(second).to eq(first)
    end

    it 'stores a p element that a script puts into a text element as a line at a save' do
      open_editor_as
      content = '<svg><text x="5" y="15">abcd</text></svg>'
      script = "function (editor, text) { text.innerHTML = 'ab<div><p>X</p><p>Y</p></div>cd'; }"

      first, second = saved_after(content, script)
      before_all = saved_after(content, "function (editor, text) { text.innerHTML = '<p>X</p>cd'; }")

      expect(text_element_of(first)).to eq("ab#{line}X</tspan>#{line}Y</tspan>#{line}cd</tspan>")
      expect(text_element_of(before_all.first)).to eq("X#{line}cd</tspan>")
      expect([second, before_all.last]).to eq([first, before_all.first])
    end

    # The save made the line of the p element first, and then found no br element after the formatting element.
    it 'starts a line after a p element in a formatting element at a save, as an insert does' do
      open_editor_as
      in_bold = "a<tspan font-weight=\"bold\">#{line}d</tspan></tspan>#{line}c</tspan>"
      script = "function (editor, text) { text.innerHTML = 'a<b><p>d</p></b>c'; }"

      inserted = put_in('<svg><text x="5" y="15">ac</text></svg>', 'text', '<b><p>d</p></b>')
      saved = saved_after(with_text, script)

      expect([text_element_of(inserted.first), text_element_of(saved.first)]).to eq([in_bold, in_bold])
      expect([inserted.last, saved.last]).to eq([inserted.first, saved.first])
    end

    # A br element with an attribute has a mark of the editor after it. That mark hid the br element at a save.
    it 'starts a line for a br element with an attribute at the end of a formatting element at a save' do
      open_editor_as
      script = <<~JS
        function (editor, text) { text.innerHTML = 'x<b>a<br class="z"></b>c'; }
      JS

      saved = saved_after(with_text, script)

      expect(text_element_of(saved.first))
        .to eq('x<tspan font-weight="bold">a</tspan><tspan class="z" x="5" dy="1.2em">c</tspan>')
      expect(saved.last).to eq(saved.first)
    end

    it 'starts no line for a p element that has only a comment before it' do
      open_editor_as

      saves = put_in(with_text, 'text', '<!--n--><p>k</p>', offset: 0)

      expect(text_element_of(saves.first)).to eq("<!--n-->k#{line}ab</tspan>")
      expect(saves.last).to eq(saves.first)
    end

    # The editor holds a CDATA section as a comment. A page shows the text of that section.
    it 'counts the text of a CDATA section as content of a line, and as text before a p element' do
      open_editor_as
      key = <<~JS
        function (editor, text) {
          editor.selection.setCursorLocation(text.firstChild, 2);
          editor.execCommand('InsertLineBreak');
        }
      JS
      insert = <<~JS
        function (editor, text) {
          var range = editor.dom.createRng();
          range.setStart(text, text.childNodes.length);
          range.collapse(true);
          editor.selection.setRng(range);
          editor.insertContent('<p>k</p>');
        }
      JS

      after_key = saved_after('<svg><text x="5" y="15">ab<![CDATA[cd]]></text></svg>', key)
      after_section = saved_after('<svg><text x="5" y="15"><![CDATA[ab]]></text></svg>', insert)

      expect(text_element_of(after_key.first)).to eq("ab#{line}<![CDATA[cd]]></tspan>")
      expect(text_element_of(after_section.first)).to eq("<![CDATA[ab]]>#{line}k</tspan>")
      expect([after_key.last, after_section.last]).to eq([after_key.first, after_section.first])
    end

    it 'puts an img element after the svg element, and keeps the bold text that held it' do
      open_editor_as
      stored = '<p><svg><text x="5" y="15">a<tspan font-weight="bold">x</tspan>b</text></svg>' \
               '<img src="/favicon.ico" />|</p>'

      expect(put_in(with_text, 'text', "<b>x#{image}</b>", mark: true)).to eq([stored, stored])
    end

    it 'puts an img element with no formatting element around it after the svg element, and keeps the text' do
      open_editor_as
      stored = '<p><svg><text x="5" y="15">axzb</text></svg><img src="/favicon.ico" /></p>'

      expect(put_in(with_text, 'text', "x#{image}z")).to eq([stored, stored])
    end

    it 'puts an img element that a script puts into a text element after the svg element at a save' do
      open_editor_as
      content = '<svg><text x="5" y="15">abcd</text></svg>'
      alone = "function (editor, text) { text.appendChild(editor.getDoc().createElement('img')).src = '/favicon.ico'; }"
      in_bold = "function (editor, text) { text.innerHTML = 'a<strong>X<img src=\"/favicon.ico\"></strong>d'; }"

      first, second = saved_after(content, alone)
      split = saved_after(content, in_bold)

      expect(first).to eq('<p><svg><text x="5" y="15">abcd</text></svg><img src="/favicon.ico" /></p>')
      expect(split.first).to eq('<p><svg><text x="5" y="15">a<tspan font-weight="bold">X</tspan>d</text></svg>' \
                                '<img src="/favicon.ico" /></p>')
      expect([second, split.last]).to eq([first, split.first])
    end

    it 'puts the elements with no form after the svg element in the order of the content at a save' do
      open_editor_as
      script = <<~JS
        function (editor, text) {
          var sub = function (content) {
            var made = editor.getDoc().createElement('sub');
            made.textContent = content;
            return made;
          };
          text.querySelector('tspan').appendChild(sub('1'));
          text.appendChild(sub('2'));
        }
      JS

      saves = saved_after('<svg><text><tspan>a</tspan>b</text></svg>', script)

      expect(saves).to eq(['<p><svg><text><tspan>a</tspan>b</text></svg><sub>1</sub><sub>2</sub></p>'] * 2)
    end
  end
end
