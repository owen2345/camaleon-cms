# frozen_string_literal: true

# The text editor of a trusted role keeps style elements. Chrome did not end a delete of selected content with
# two such elements when nothing stood after the selection, and the tab stayed busy. Without the fix, each
# example here thus ends with a timeout of the browser driver.
RSpec.describe 'A delete of style elements in the text editor of a trusted role', :js do
  include_context 'with the content editor of a post'

  let(:styles) { '<style>.x{}</style><style>.y{}</style>' }

  # Selects from the first text to the last text of the content, without the first and the last letter.
  def select_in(content)
    page.execute_script(<<~JS, content)
      var editor = tinymce.get('post_content'), range = editor.dom.createRng();
      editor.setContent(arguments[0]);
      editor.undoManager.clear();
      editor.undoManager.add();
      editor.focus();
      var blocks = editor.getBody().querySelectorAll('p');
      range.setStart(blocks[0].firstChild, 1);
      range.setEnd(blocks[blocks.length - 1].lastChild, 2);
      editor.selection.setRng(range);
    JS
  end

  def content_now
    page.evaluate_script("tinymce.get('post_content').getContent()").delete("\n")
  end

  it 'replaces the selected content with a typed letter, and an undo brings it back' do
    open_editor_as
    content = "<p>one</p>#{styles}<p>two</p>"

    select_in(content)
    page.driver.browser.action.send_keys('X').perform
    # Chrome moves the style elements of the selection to the end of the editor.
    expect(content_now).to eq("<p>oXo</p>#{styles}")
    page.execute_script("tinymce.get('post_content').undoManager.undo()")
    expect(content_now).to eq(content)
  end

  it 'replaces the selected content with an insert' do
    open_editor_as

    select_in('<p>one<style>.x{}</style></p><style>.y{}</style><p>two</p>')
    page.execute_script("tinymce.get('post_content').insertContent('X')")
    expect(content_now).to eq("<p>oXo</p>#{styles}")
  end

  # TinyMCE added one undo level after the insert and one more after the paste command. Only an attribute of the
  # editor was different in the two, so the first undo showed no change.
  it 'brings the content back with one undo after a paste over a style element' do
    open_editor_as
    content = '<p>one</p><style>.x{}</style><p>two</p>'

    select_in(content)
    page.execute_script(<<~JS)
      var editor = tinymce.get('post_content');
      editor.execCommand('mceInsertClipboardContent', false, { content: 'X' });
    JS
    expect(content_now).to eq('<p>oXo</p><style>.x{}</style>')
    page.execute_script("tinymce.get('post_content').undoManager.undo()")
    expect(content_now).to eq(content)
  end

  it 'deletes the selected content of one paragraph at the Delete key and at the Delete command' do
    open_editor_as

    select_in("<p>one#{styles}two</p>")
    page.driver.browser.action.send_keys(:delete).perform
    expect(content_now).to eq("<p>oo</p>#{styles}")
    select_in("<p>one#{styles}two</p>")
    page.execute_script("tinymce.get('post_content').execCommand('Delete')")
    expect(content_now).to eq("<p>oo</p>#{styles}")
  end

  # The document of an inline editor is the page itself, so a delete command of the page still reaches the code.
  it 'stops no delete command of the page after the page removes an inline editor' do
    open_editor_as
    page.execute_script(<<~JS)
      $('<div id="inline_editor"><p>a</p></div>').appendTo('body');
      tinymce.init(cama_get_tinymce_settings({ selector: '#inline_editor', inline: true }));
    JS
    wait_until { page.evaluate_script("!!(tinymce.get('inline_editor') || {}).initialized") }
    result = page.evaluate_script(<<~JS)
      (function () {
        tinymce.get('inline_editor').remove();
        var field = $('<textarea>one</textarea>').appendTo('body').focus().select();
        document.execCommand('delete');
        return field.val();
      })()
    JS

    expect(result).to eq('')
  end
end
