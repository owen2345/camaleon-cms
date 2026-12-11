// The confirm step of a save (docs/security/permissions.md, "The confirm step"). The save scan refuses
// nothing from a trusted role, such as an administrator. So a text editor value of such a role can hold
// markup that the scan refuses from other roles. Before the browser sends a form with a text editor, this
// script asks the markup check of the server for the refused parts of each text editor value.
// - No value holds a refused part: the script sends the form.
// - A value holds a refused part: the confirm dialog box lists the parts, and the author decides.
// - The check gives no result: the warning dialog box says so, and the script does not send the form.
//
// A text editor textarea carries data attributes (cama_markup_check_data of the admin helpers): the
// reference of its record, the address of the check, the texts of the two dialog boxes and, for a custom
// field, its slug. A form with no such textarea is sent as before. The script holds no text of its own.
var CamaMarkupCheck = {
    // The longest wait for the answer of the check, in milliseconds. After it, the warning dialog box opens.
    wait_ms: 30000
};

(function ($) {
    var FIELD = 'textarea[data-cama-markup-check]';
    var DIALOG = 'cama_markup_check_dialog';
    // The form and the values of the last check that let the save pass. _post.js and camaleon_admin_ajax
    // can stop the submit that this script sends, and send it again later. So the same submit can come a
    // second time: a submit of this form with these values passes with no new check.
    var passed = null;
    // A check waits for its answer, or a dialog box waits for the author. A second submit gets no check
    // of its own, and it is not sent.
    var busy = false;

    // On the document, in the capture phase. So the listener runs before each other submit listener of
    // the page, and for each form, also a form that came later: camaleon_admin_ajax loads pages in place.
    document.addEventListener('submit', function (event) {
        if (stops_submit(event.target, event.submitter || null)) {
            event.preventDefault();
            event.stopImmediatePropagation();
        }
    }, true);

    // A script can send a form with the trigger of jQuery: $(form).submit(). jQuery then runs its own
    // listeners and sends the form, and the browser fires no submit event. The "Save pending" link of
    // the post form does this. jQuery calls this hook before the listeners, and a return value of false
    // cancels the trigger. A script that calls form.submit() itself fires no event and reaches no hook,
    // so that submit gets no check.
    var special = $.event.special.submit = $.event.special.submit || {};
    var special_trigger = special.trigger;
    special.trigger = function () {
        if (stops_submit(this, null)) return false;
        if (special_trigger) return special_trigger.apply(this, arguments);
    };

    // True when the submit of a form must not go on now: the script started a check for it, or another
    // check is not finished. False for a form with no text editor of the confirm step, for a form that
    // is not valid, and for the values that passed a check.
    function stops_submit(form, submitter) {
        if (!form || form.nodeName !== 'FORM') return false;
        var fields = check_fields(form);
        if (!fields.length) return false;
        if (busy) return true;
        var save = {form: form, submitter: submitter, fields: fields, texts: texts_of(fields[0])};
        try {
            // Before the validation: the validator reads the textarea of a text editor.
            sync_editors(form, fields);
            // A form that is not valid is not sent. Its validator shows the errors, as before.
            var validator = $(form).data('validator');
            if (validator && !validator.cancelSubmit && !$(form).valid()) return false;
            save.request = check_request(save);
            if (passed && passed.form === form && passed.values === save.request.values) return false;
        } catch (error) {
            // The script cannot read the values, so it cannot know if one holds a refused part.
            busy = true;
            no_result(save, error);
            return true;
        }
        busy = true;
        try { send_check(save); }
        catch (error) { no_result(save, error); }
        return true;
    }

    // The text editor textareas of the form that carry a reference. A translated field is one hidden
    // textarea and one copy of it for each language. The copies carry the same data attributes, and only
    // the hidden textarea holds the whole value.
    function check_fields(form) {
        return $(form.elements).filter(FIELD).not('.translate-item').get();
    }

    function texts_of(field) {
        try { return JSON.parse($(field).attr('data-cama-markup-check-texts')) || {}; }
        catch (error) { return {}; }
    }

    // Writes the content of each text editor of the form to its textarea, as sync_editors of _post.js
    // does. The submit does not reach the listener of TinyMCE that does this.
    // - A textarea that already holds the content of its text editor gets no change event. A change
    //   listener of the page, such as one of a plugin, thus runs only for a new value.
    // - A translated field is one hidden textarea and one copy of it for each language. The translator
    //   writes the hidden textarea again from the copies at its own event, change_in.
    function sync_editors(form, fields) {
        if (typeof tinymce === 'object' && tinymce && tinymce.editors) {
            $.each($.grep(tinymce.editors, function (editor) { return editor.initialized; }), function (i, editor) {
                var element = editor.getElement(), content = editor.getContent();
                if (!element || !(element.form === form || $.contains(form, element))) return;
                if ($(element).val() !== content) $(element).val(content).trigger('change');
            });
        }
        $(fields).filter('.translated-item').each(function () {
            $(this).siblings('.trans_panel').find('.translate-item').first().trigger('change_in');
        });
    }

    // The request to the check action: the reference, the content of a post as `content`, and the values
    // of each custom field as `fields[slug][]`. `values` is the same data as one text, for the comparison
    // with the values that passed.
    function check_request(save) {
        var first = $(save.fields[0]);
        var data = {reference: first.attr('data-cama-markup-check')};
        $.each(save.fields, function (i, field) {
            var slug = $(field).attr('data-cama-markup-check-field');
            if (slug == null) { data.content = field.value; return; }
            data.fields = data.fields || {};
            (data.fields[slug] = data.fields[slug] || []).push(field.value);
        });
        return {url: first.attr('data-cama-markup-check-url'), data: data, values: JSON.stringify(data)};
    }

    // The page shows the wait overlay until the answer comes. An answer with an error status, an answer
    // that is no JSON and no answer in CamaMarkupCheck.wait_ms are all a check with no result.
    function send_check(save) {
        var token = $('meta[name="csrf-token"]').attr('content');
        showLoading();
        $.ajax({
            type: 'POST',
            url: save.request.url,
            data: save.request.data,
            dataType: 'json',
            headers: token ? {'X-CSRF-Token': token} : {},
            timeout: CamaMarkupCheck.wait_ms
        }).then(function (answer) { after_answer(save, answer); }, function () { after_answer(save, null); });
    }

    function after_answer(save, answer) {
        hideLoading();
        // Another page loaded in place while the check ran, so the form left the page.
        if (!$.contains(document, save.form)) { busy = false; return; }
        try {
            var refused = answer && answer.refused;
            if (!$.isArray(refused)) show_warning(save);
            else if (refused.length) show_confirm(save, refused);
            else send_save(save);
        } catch (error) {
            no_result(save, error);
        }
    }

    // The script itself raised an error after it stopped the submit: the warning dialog box opens, as
    // for a check with no result. When the dialog box cannot open either, the next submit gets a new
    // check.
    function no_result(save, error) {
        hideLoading();
        try { show_warning(save); }
        catch (dialog_error) { busy = false; report_later(dialog_error); }
        report_later(error);
    }

    // Sends the submit again in full, as send_held_submit of _post.js does: requestSubmit with the button
    // that made the submit. So the validation, each other submit listener and the default action run, and
    // the browser sends the name, the value and the formaction of the button. Safari before 16 has no
    // requestSubmit and gets the trigger of jQuery.
    function send_save(save) {
        var form = save.form, submitter = save.submitter;
        busy = false;
        if (!$.contains(document, form)) return;
        passed = {form: form, values: save.request.values};
        // requestSubmit throws for a submitter that is not a submit button of this form.
        if (!(submitter && submitter.form === form && /^(submit|image)$/i.test(submitter.type))) submitter = null;
        if (form.requestSubmit) form.requestSubmit(submitter || undefined);
        else $(form).trigger('submit');
    }

    // Runs the check again, after "Try again".
    function check_again(save) {
        try {
            sync_editors(save.form, save.fields);
            save.request = check_request(save);
            send_check(save);
        } catch (error) {
            no_result(save, error);
        }
    }

    // Each name and each text goes into the page as text, never as HTML: a name comes from the markup
    // of a value.
    function show_confirm(save, refused) {
        var texts = save.texts;
        var body = $('<div></div>').append($('<p></p>').text(texts.confirm_intro));
        $.each(refused, function (i, value) {
            var section = $('<div class="cama_markup_check_value"></div>').appendTo(body);
            section.append($('<h4></h4>').text(label_of(save, value)));
            add_parts(section, 'cama_markup_check_new', texts.new_parts, value['new']);
            add_parts(section, 'cama_markup_check_stored', texts.stored_parts, value.stored);
            if (value.more) section.append($('<p class="cama_markup_check_more"></p>').text(value.more));
        });
        open_dialog('cama_markup_check_confirm', texts.confirm_title, body, [
            {text: texts.save_anyway, css: 'btn-warning', action: function () { send_save(save); }},
            {text: texts.back_to_editor, css: 'btn-default'}
        ]);
    }

    function add_parts(section, css, title, parts) {
        if (!parts || !parts.length) return;
        var group = $('<div></div>').addClass(css).appendTo(section);
        group.append($('<strong></strong>').text(title));
        var list = $('<ul></ul>').appendTo(group);
        $.each(parts, function (i, part) { list.append($('<li></li>').text(part)); });
    }

    // The label of the field of a value, from the form: the label of the content, or the label of the
    // custom field without its required mark and its shortcode.
    function label_of(save, value) {
        var field = $.grep(save.fields, function (candidate) {
            var slug = $(candidate).attr('data-cama-markup-check-field');
            return value.kind === 'field' ? slug === value.slug : slug == null;
        })[0];
        if (!field) return value.slug || '';
        var label = $(field).closest('.item-custom-field, .form-group').children('label').first();
        var text = label.clone().find('em, small').remove().end().text().replace(/\s+/g, ' ').trim();
        return text || value.slug || field.name;
    }

    // The check gave no result, so nothing is saved: the dialog box has no button that sends the form.
    function show_warning(save) {
        var texts = save.texts;
        open_dialog('cama_markup_check_warning', texts.warning_title, $('<p></p>').text(texts.warning_message), [
            {text: texts.try_again, css: 'btn-primary', action: function () { check_again(save); }},
            {text: texts.back_to_editor, css: 'btn-default'}
        ]);
    }

    // One dialog box of the confirm step. It stays open until the author clicks one of its buttons: it
    // has no close button, and a click beside it or the Escape key does not close it. The action of a
    // button runs after the dialog box closed. A button with no action returns to the editor.
    //
    // open_modal shows a dialog box again when one with the same id is on the page, also one that
    // closes at that moment. So a new dialog box waits until the last one left the page.
    function open_dialog(id, title, body, buttons) {
        if ($('.' + DIALOG).length) { setTimeout(function () { open_dialog(id, title, body, buttons); }, 50); return; }
        var chosen = null;
        var footer = $('<div class="modal-footer"></div>');
        $.each(buttons, function (i, button) {
            $('<button type="button" class="btn"></button>').addClass(button.css).text(button.text).appendTo(footer).click(function () {
                chosen = button;
                $(this).closest('.modal').modal('hide');
            });
        });
        open_modal({
            id: id,
            title: cama_escape_html(title || ''),
            content: body,
            modal_settings: {backdrop: 'static', keyboard: false},
            callback: function (dialog) {
                dialog.addClass(DIALOG).find('.modal-header .close').remove();
                dialog.find('.modal-content').append(footer);
            },
            on_close: function () {
                if (chosen && chosen.action) chosen.action();
                else busy = false;
            }
        });
    }

    // Reports an error of the script as an uncaught error, after the code that handles it.
    function report_later(error) {
        setTimeout(function () { throw error; });
    }
})(jQuery);
