# frozen_string_literal: true

require 'rails_helper'

RSpec.describe UserService do
  include ActiveSupport::Testing::TimeHelpers

  subject(:service) { described_class.new }

  describe '#register_user' do
    context 'with valid arguments' do
      let(:user) { service.register_user(email: 'new@example.com', password: 'secret123') }

      it 'persists the user' do
        expect(user).to be_persisted
      end

      it 'stores only the digest of the activation token' do
        expect(user.reload.activation_token_digest).to eq(User.digest_activation_token(user.activation_token))
      end

      it 'expires the activation token after 10 minutes' do
        freeze_time do
          expect(user.activation_token_expires_at).to eq(10.minutes.from_now)
        end
      end

      it 'does not mark the user as registered yet' do
        expect(user.registered_at).to be_nil
      end

      it 'queues the activation email with the plain token' do
        expect { user }.to have_enqueued_mail(UserMailer, :activation_email)
          .with(params: { user: instance_of(User), token: be_present }, args: [])
      end
    end

    context 'with invalid arguments' do
      let(:user) { service.register_user(email: '', password: 'short') }

      it 'does not persist the user' do
        expect(user).not_to be_persisted
      end

      it 'exposes the validation errors' do
        expect(user.errors.attribute_names).to include(:email, :password)
      end

      it 'does not send an email' do
        expect { user }.not_to have_enqueued_mail(UserMailer, :activation_email)
      end
    end

    context 'when the email is already taken' do
      before { service.register_user(email: 'taken@example.com', password: 'secret123') }

      it 'returns the uniqueness error' do
        user = service.register_user(email: 'TAKEN@example.com', password: 'secret123')
        expect(user.errors.of_kind?(:email, :taken)).to be(true)
      end
    end
  end

  describe '#resend_activation_email' do
    let!(:user) { service.register_user(email: 'new@example.com', password: 'secret123') }
    let!(:old_token) { user.activation_token }

    context 'when the current token is still valid' do
      before { travel(User::ACTIVATION_TOKEN_TTL - 1.second) }

      it 'does not send an email' do
        expect { service.resend_activation_email('new@example.com') }
          .not_to have_enqueued_mail(UserMailer, :activation_email)
      end

      it 'returns nil' do
        expect(service.resend_activation_email('new@example.com')).to be_nil
      end

      it 'keeps the current token and expiry' do
        expect { service.resend_activation_email('new@example.com') }
          .not_to(change { user.reload.attributes.values_at('activation_token_digest', 'activation_token_expires_at') })
      end

      it 'leaves the current link working' do
        service.resend_activation_email('new@example.com')

        expect(service.activate_user(old_token)).to eq(user)
      end
    end

    context 'when the current token has expired' do
      before { travel(User::ACTIVATION_TOKEN_TTL + 1.second) }

      it 'queues a new activation email' do
        expect { service.resend_activation_email('new@example.com') }
          .to have_enqueued_mail(UserMailer, :activation_email)
      end

      it 'returns the user' do
        expect(service.resend_activation_email('new@example.com')).to eq(user)
      end

      it 'regenerates the token' do
        expect { service.resend_activation_email('new@example.com') }
          .to(change { user.reload.activation_token_digest })
      end

      it 'makes the new token valid for another 10 minutes' do
        service.resend_activation_email('new@example.com')

        expect(user.reload.activation_token_expires_at).to be_within(1.second).of(User::ACTIVATION_TOKEN_TTL.from_now)
      end

      it 'sends a link that activates the account' do
        new_token = service.resend_activation_email('new@example.com').activation_token

        expect(service.activate_user(new_token)).to eq(user)
      end

      it 'keeps the old link unusable' do
        service.resend_activation_email('new@example.com')

        expect(service.activate_user(old_token)).to be_nil
      end

      it 'matches the email regardless of case and surrounding spaces' do
        expect(service.resend_activation_email('  NEW@example.com ')).to eq(user)
      end
    end

    context 'when the user has already activated' do
      before { service.activate_user(old_token) }

      it 'does not send an email' do
        expect { service.resend_activation_email('new@example.com') }
          .not_to have_enqueued_mail(UserMailer, :activation_email)
      end

      it 'does not create a new token' do
        service.resend_activation_email('new@example.com')

        expect(user.reload.activation_token_digest).to be_nil
      end
    end

    it 'returns nil for an unknown email' do
      expect(service.resend_activation_email('nobody@example.com')).to be_nil
    end

    it 'returns nil for a blank email' do
      expect(service.resend_activation_email('')).to be_nil
    end
  end

  describe '#activate_user' do
    let!(:user) { service.register_user(email: 'new@example.com', password: 'secret123') }
    let(:token) { user.activation_token }

    context 'with a matching token' do
      it 'removes the activation token and sets registered_at' do
        service.activate_user(token)

        expect(user.reload).to have_attributes(
          activation_token_digest: nil, activation_token_expires_at: nil, registered_at: be_present
        )
      end

      it 'cannot be used twice' do
        service.activate_user(token)

        expect(service.activate_user(token)).to be_nil
      end
    end

    context 'when the token has expired' do
      before { travel(User::ACTIVATION_TOKEN_TTL + 1.second) }

      it 'returns nil' do
        expect(service.activate_user(token)).to be_nil
      end

      it 'does not register the user' do
        service.activate_user(token)

        expect(user.reload.registered_at).to be_nil
      end
    end

    it 'still accepts the token just before it expires' do
      travel(User::ACTIVATION_TOKEN_TTL - 1.second)

      expect(service.activate_user(token)).to eq(user)
    end

    it 'does not accept the stored digest as a token' do
      expect(service.activate_user(user.activation_token_digest)).to be_nil
    end

    it 'returns nil for an unknown token' do
      expect(service.activate_user('nope')).to be_nil
    end

    it 'returns nil for a blank token' do
      expect(service.activate_user(nil)).to be_nil
    end
  end
end
