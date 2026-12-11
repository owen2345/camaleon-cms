module CamaleonCms
  module Admin
    module ApplicationHelper
      # include CamaleonCms::Admin::ApiHelper
      include CamaleonCms::Admin::MenusHelper
      include CamaleonCms::Admin::PostTypeHelper
      include CamaleonCms::Admin::CategoryHelper
      include CamaleonCms::Admin::CustomFieldsHelper

      # The signed reference that a form gives to the markup check for its record
      # (CamaleonCms::MarkupCheck.reference). nil when the save scan does not trust the current user
      # for the record: the form of such a user sends no check.
      def cama_markup_check_reference(record)
        references = (@cama_markup_check_references ||= {}.compare_by_identity)
        references[record] = CamaleonCms::MarkupCheck.reference(record) unless references.key?(record)
        references[record]
      end

      # The texts of the two dialog boxes of the confirm step that the server does not send with an
      # answer of the check. The script shows the warning dialog box also when the server gives no
      # answer, so the form carries these texts.
      MARKUP_CHECK_TEXT_KEYS = %i[confirm_title confirm_intro new_parts stored_parts save_anyway back_to_editor
                                  warning_title warning_message try_again].freeze

      # The data attributes that a text editor textarea carries for the script of the confirm step
      # (_markup_check.js), as a Hash for the `data` option of a tag helper. `slug` is the slug of a
      # custom field, and nil for the content of a post. The Hash is empty when the form gets no
      # reference, and the script then sends no check.
      # - `cama-markup-check`: the reference of the record.
      # - `cama-markup-check-url`: the address of the check action.
      # - `cama-markup-check-texts`: the texts of MARKUP_CHECK_TEXT_KEYS in the admin language, as JSON.
      # - `cama-markup-check-field`: the slug of the custom field.
      def cama_markup_check_data(record, slug = nil)
        reference = cama_markup_check_reference(record)
        return {} if reference.nil?

        { 'cama-markup-check' => reference, 'cama-markup-check-url' => cama_admin_markup_check_path,
          'cama-markup-check-texts' => cama_markup_check_texts, 'cama-markup-check-field' => slug }.compact
      end

      # The texts of MARKUP_CHECK_TEXT_KEYS in the admin language, as JSON.
      def cama_markup_check_texts
        @cama_markup_check_texts ||=
          MARKUP_CHECK_TEXT_KEYS.index_with { |key| CamaleonCms::MarkupCheck.text(key) }.to_json
      end

      # render pagination for current items
      # items is a will pagination object
      # sample: <%= cama_do_pagination(@posts) %>
      def cama_do_pagination(items, *will_paginate_options)
        will_paginate_options = will_paginate_options.extract_options!
        custom_class = will_paginate_options.delete(:panel_class)
        content_tag(:div, class: "row #{custom_class} pagination_panel cama_ajax_request") do
          concat(content_tag(:div, class: 'col-md-10') do
            will_paginate(items, will_paginate_options)
          rescue StandardError
            ''
          end)
          concat(content_tag(:div, class: 'col-md-2 text-right total-items') do
            content_tag(:strong) do
              total = begin
                items.total_entries
              rescue StandardError
                items.count
              end
              "#{I18n.t('camaleon_cms.admin.table.total', default: 'Total')}: #{total}"
            end
          end)
        end
      end

      # print code with auto copy
      def cama_shortcode_print(code)
        content_tag(
          :input, nil, class: 'code_style', readonly: true, onmousedown: 'this.clicked = 1;',
                       onfocus: 'if (!this.clicked) this.select(); else this.clicked = 2;',
                       onclick: 'if (this.clicked == 2) this.select(); this.clicked = 0;', tabindex: '-1', value: code
        )
      end
    end
  end
end
