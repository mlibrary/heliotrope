# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Hyrax::Actors::OrderedMembersActor do
  describe '#attach_ordered_members_to_work' do
    let(:user) { build(:user) }
    let(:existing) { build(:file_set) }
    let(:first_file_set) { build(:file_set) }
    let(:second_file_set) { build(:file_set) }
    let(:actor) { described_class.new([first_file_set, second_file_set], user) }
    let(:work) { instance_double(Monograph, id: 'work-id', new_record?: false, ordered_members: [existing]) }

    it 'appends members and publishes both events for each after saving, inside the lock' do
      locked = false
      expect(actor).to receive(:acquire_lock_for).with('work-id') do |&block|
        locked = true
        block.call
      ensure
        locked = false
      end
      expect(work).to receive(:reload).ordered
      expect(work).to receive(:ordered_members=).with([existing, first_file_set, second_file_set]).ordered
      expect(work).to receive(:save).ordered
      [first_file_set, second_file_set].each do |file_set|
        expect(Hyrax.publisher).to receive(:publish).with('file.set.attached', file_set: file_set, user: user).ordered do
          expect(locked).to be true
        end
        expect(Hyrax.publisher).to receive(:publish).with('object.metadata.updated', object: file_set, user: user).ordered do
          expect(locked).to be true
        end
      end

      actor.attach_ordered_members_to_work(work)
    end
  end
end
