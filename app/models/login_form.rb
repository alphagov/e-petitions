class LoginForm
  include BaseForm

  attribute :username, :string
  attribute :password, :string

  strip_attribute :username, :password

  validate do
    errors.add(:username, :blank) unless username.present?
    errors.add(:password, :blank) unless password.present?

    if errors.none?
      errors.add(:username, :invalid) unless authenticated?
    end
  end

  private

  def authenticated?
    Site.authenticate(username, password)
  end
end
