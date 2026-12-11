# frozen_string_literal: true

module CamaleonCms
  # The markup check of the admin panel (docs/security/permissions.md). The save scan refuses nothing
  # from a trusted role, so a text editor value of such a role can hold markup that the scan refuses
  # from other roles. Before a save, this check names each refused part of each text editor value of
  # a form. It also says which of these parts the stored value already holds.
  #
  # The check stores nothing, and it refuses and changes no value. A form names its record with a
  # signed reference, which only a role that the save scan trusts for the record gets.
  class MarkupCheck
    # The largest number of refused parts that the answer lists for one value.
    MAX_LISTED_PARTS = 20
    # The name of the message verifier that signs a reference.
    VERIFIER_NAME = 'camaleon_cms/markup_check'
    TEXTS_SCOPE = 'camaleon_cms.admin.markup_check'

    class << self
      # The reference that a form gives to the check for its record: the class name and the id of the
      # record, and the ids of the user and the site of the current request. Rails signs it, so a
      # browser cannot change it. It does not expire, because an author can keep a form open for hours.
      #
      # nil when the save scan does not trust the author of the current request for the record. The
      # form of a draft buffer gets the reference of the post of that buffer, because the save of
      # that form updates the post.
      def reference(record)
        record = checked_record(record)
        return unless record.is_a?(ActiveRecord::Base)
        return unless CamaleonCms::CustomFieldsRelationship.author_trusted_for_values_of?(record)

        verifier.generate({ 'class' => record.class.name, 'id' => record.id,
                            'user' => CurrentRequest.user.id, 'site' => CurrentRequest.site.id })
      end

      # The check for the record of a reference. nil for a reference that Rails did not sign, and
      # for the reference of another user or of another site.
      def for_reference(reference, user:, site:)
        data = verified(reference)
        return unless data.is_a?(Hash) && user.present? && site.present?
        return unless data['user'] == user.id && data['site'] == site.id

        record_class = data['class'].to_s.safe_constantize
        new(record_class, data['id']) if record_class.is_a?(Class) && record_class < ActiveRecord::Base
      end

      # A text of the check in the current language, or in English when that language has no
      # translation. The English default keeps its placeholders, so I18n fills in each name one time.
      def text(key, **values)
        full_key = "#{TEXTS_SCOPE}.#{key}"
        I18n.t(full_key, **values, default: I18n.t(full_key, locale: :en))
      end

      private

      def verifier
        Rails.application.message_verifier(VERIFIER_NAME)
      end

      def verified(reference)
        verifier.verified(reference) if reference.is_a?(String)
      end

      # The record that the save of a form updates: the model of a decorator, and the post of a draft
      # buffer.
      def checked_record(record)
        record = record.object if record.is_a?(Draper::Decorator)
        draft_buffer = record.is_a?(CamaleonCms::Post) && record.draft_child? && record.parent.present?
        draft_buffer ? record.parent : record
      end
    end

    def initialize(record_class, record_id)
      @record_class = record_class
      @record_id = record_id
    end

    # The values that hold a refused part, each as a Hash for the JSON answer:
    # - `kind`: `content` for the content of a post, `field` for a custom field.
    # - `slug`: the slug of the custom field.
    # - `new`: the text of each refused part that the stored value does not hold.
    # - `stored`: the text of each refused part that the stored value holds too.
    # - `more`: a text with the number of the parts over MAX_LISTED_PARTS, or nil.
    #
    # `content` is the new content of a post. `fields` gives the new values of each custom field by
    # its slug. A field can hold more than one value, and no id links a new value to a stored value.
    # So the check compares all new values of a field with all its stored values.
    #
    # Raises ActiveRecord::RecordNotFound when the record of the reference does not exist any more.
    def refused(content: nil, fields: {})
      listed = []
      if content.is_a?(String)
        entry = compared(content_parts([content]), -> { content_parts(stored_content) })
        listed << { kind: 'content' }.merge(entry) if entry
      end
      field_values(fields).each do |slug, values|
        entry = compared(field_parts(values), -> { field_parts(stored_field_values(slug)) })
        listed << { kind: 'field', slug: slug }.merge(entry) if entry
      end
      listed
    end

    private

    # The record of the reference, or nil for a new record, which has no id and no stored value.
    def record
      return if @record_id.nil?

      @record ||= @record_class.find(@record_id)
    end

    # The new values of each field as a list of texts. Request parameters can give one value as a
    # text, and a list as a Hash of its indexes.
    def field_values(fields)
      fields = fields.to_unsafe_h if fields.respond_to?(:to_unsafe_h)
      return {} unless fields.is_a?(Hash)

      fields.to_h do |slug, values|
        values = values.values if values.is_a?(Hash)
        [slug.to_s, Array(values).grep(String)]
      end
    end

    def stored_content
      stored = record
      stored.is_a?(CamaleonCms::Post) ? [stored[:content]] : []
    end

    def stored_field_values(slug)
      stored = record
      return [] unless stored.respond_to?(:custom_field_values)

      stored.custom_field_values.where(custom_field_slug: slug).pluck(:value)
    end

    # The refused parts of the content of a post, as the markup scan of a post save reads it.
    def content_parts(values)
      values.flat_map do |value|
        next [] if value.blank?
        next [too_large_part] if CamaleonCms::UnsafeMarkup.too_large?(value)

        CamaleonCms::UnsafeMarkup.refused_parts(
          value, tags: CamaleonCms::Post::CONTENT_ALLOWED_TAGS, attributes: CamaleonCms::Post::CONTENT_ALLOWED_ATTRIBUTES
        )
      end.uniq
    end

    def field_parts(values)
      values.flat_map { |value| CamaleonCms::CustomFieldsRelationship.markup_refused_parts(value) }.uniq
    end

    def too_large_part
      CamaleonCms::UnsafeMarkup::RefusedPart.new(kind: :too_large)
    end

    # The answer for one value, or nil when the new value holds no refused part. It reads the stored
    # value only for a new value with a refused part. It lists the new parts first.
    def compared(new_parts, stored_parts)
      return if new_parts.empty?

      stored_parts = stored_parts.call
      added = (new_parts - stored_parts).first(MAX_LISTED_PARTS)
      kept = (new_parts & stored_parts).first(MAX_LISTED_PARTS - added.size)
      others = new_parts.size - added.size - kept.size
      { new: added.map { |part| part_text(part) }, stored: kept.map { |part| part_text(part) },
        more: (self.class.text(:more_parts, count: others) if others > 0) }
    end

    def part_text(part)
      self.class.text("parts.#{part.kind}", element: part.element, name: part.name)
    end
  end
end
