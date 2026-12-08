enum LoginType {
  otp("Otp"),
  email("Email"),
  google("Google"),
  apple("Apple");

  final String name;

  const LoginType(this.name);
}

/// What the phone OTP is for: logging in (new users) or setting a password.
enum OtpPurpose { login, setPassword }
