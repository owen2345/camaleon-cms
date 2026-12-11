# frozen_string_literal: true

# The markup check of the admin panel shows its texts in the admin language. So each admin locale
# file holds each text of the check, with the names that the English text interpolates.
RSpec.describe 'The markup check texts of the admin locale files' do # rubocop:disable RSpec/DescribeClass
  locale_dir = File.expand_path('../../config/locales/camaleon_cms/admin', __dir__)
  files = Dir[File.join(locale_dir, '*.yml')]

  # The texts of the check in a locale file, each by its key path: { 'parts.element' => 'the ...' }.
  def texts_of(path)
    texts = YAML.load_file(path).values.first.dig('camaleon_cms', 'admin', 'markup_check')
    flat(texts || {})
  end

  def flat(texts, prefix = nil)
    texts.each_with_object({}) do |(key, text), list|
      path = [prefix, key].compact.join('.')
      text.is_a?(Hash) ? list.merge!(flat(text, path)) : list[path] = text
    end
  end

  def placeholders(text)
    text.scan(/%\{\w+\}/).sort
  end

  let(:english) { texts_of(File.join(locale_dir, 'en.yml')) }

  it 'reads 12 admin locale files' do
    expect(files.size).to eq(12)
  end

  it 'has an English text for each kind of refused part, and for no other kind' do
    kinds = english.keys.grep(/\Aparts\./).map { |key| key.delete_prefix('parts.').to_sym }

    expect(kinds).to match_array(CamaleonCms::UnsafeMarkup::REFUSED_PART_KINDS)
  end

  files.each do |path|
    name = File.basename(path)

    it "has each key of en.yml in #{name}, and no other key" do
      expect(texts_of(path).keys).to match_array(english.keys)
    end

    it "keeps the names that each English text interpolates in #{name}" do
      texts_of(path).each do |key, text|
        expect(placeholders(text)).to eq(placeholders(english.fetch(key))), key
      end
    end
  end
end
