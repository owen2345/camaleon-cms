# frozen_string_literal: true

# The index of a field form is in the names of its inputs. When two fields of a group have one index,
# the server reads them as one field, and a save loses one of them. So the index must not come from
# the time and Kernel#rand: two requests of one second can get the same number.
RSpec.describe 'the form of a new custom field', type: :request do
  include ActiveSupport::Testing::TimeHelpers

  init_site

  let(:current_site) { Cama::Site.first.decorate }

  def field_index(key)
    post "/admin/settings/custom_fields/get_items/#{key}"
    response.body[/name="fields\[([^\]]+)\]\[name\]"/, 1]
  end

  # At one frozen time and with one seed, Kernel#rand gives each request the same numbers.
  def field_index_with_seed(key)
    previous_seed = srand(1)
    field_index(key)
  ensure
    srand(previous_seed)
  end

  before { sign_in_as(create(:user, role: 'admin', site: current_site), site: current_site) }

  it 'gives each new field its own index' do
    freeze_time do
      field_index('text_box') # the first request can read more numbers from Kernel#rand
      indexes = %w[text_box text_area].map { |key| field_index_with_seed(key) }

      expect(indexes).to all(be_present)
      expect(indexes.uniq.size).to eq(2)
    end
  end
end
