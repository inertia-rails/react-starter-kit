# frozen_string_literal: true

class UsersController < InertiaController
  skip_before_action :authenticate, only: %i[new create]
  before_action :require_no_authentication, only: %i[new create]

  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_back_or_to sign_up_path, allow_other_host: false, alert: "Too many attempts. Try again later" }

  def new
    @user = User.new

    render inertia: { team_invitation: team_invitation }
  end

  def create
    @user = User.new(user_params)

    if @user.save
      session_record = @user.sessions.create!
      cookies.signed.permanent[:session_token] = { value: session_record.id, httponly: true }

      send_email_verification
      redirect_to dashboard_path, notice: "Welcome! You have signed up successfully"
    else
      redirect_back_or_to sign_up_path, allow_other_host: false, inertia: { errors: @user.errors }
    end
  end

  def destroy
    user = Current.user
    if user.authenticate(params[:password_challenge] || "")
      unless user.destroy
        return redirect_to settings_teams_path, alert: user.errors.full_messages.to_sentence
      end
      Current.session = nil
      redirect_to root_path, notice: "Your account has been deleted", inertia: { clear_history: true }
    else
      redirect_to settings_profile_path, inertia: { errors: { password_challenge: "Password challenge is invalid" } }
    end
  end

  private

  def user_params
    params.permit(:email, :name, :password, :password_confirmation)
  end

  def send_email_verification
    UserMailer.with(user: @user).email_verification.deliver_later
  end
end
