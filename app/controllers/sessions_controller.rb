# frozen_string_literal: true

class SessionsController < InertiaController
  skip_before_action :authenticate, only: %i[new create]
  before_action :require_no_authentication, only: %i[new create]
  before_action :set_session, only: :destroy

  rate_limit to: 10, within: 3.minutes, only: :create,
    with: -> { redirect_back_or_to sign_in_path, allow_other_host: false, alert: "Too many attempts. Try again later" }

  def new
    render inertia: { team_invitation: team_invitation }
  end

  def create
    if user = User.authenticate_by(email: params[:email], password: params[:password])
      @session = user.sessions.create!
      cookies.signed.permanent[:session_token] = { value: @session.id, httponly: true }

      redirect_to url_from(session.delete(:return_to_after_sign_in)) || dashboard_path, notice: "Signed in successfully"
    else
      redirect_back_or_to sign_in_path, allow_other_host: false, alert: "That email or password is incorrect"
    end
  end

  def destroy
    destination = @session == Current.session ? sign_in_path : settings_sessions_path
    @session.destroy!
    redirect_to destination, notice: "That session has been logged out", inertia: { clear_history: true }
  end

  private

  def set_session
    @session = Current.user.sessions.find(params[:id])
  end
end
