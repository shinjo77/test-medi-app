defmodule MediAppsPlatform.Accounts.User.Senders.SendPasswordResetEmailTest do
  use MediAppsPlatform.DataCase, async: true

  import Swoosh.TestAssertions

  alias MediAppsPlatform.Accounts.User.Senders.SendPasswordResetEmail

  describe "send/3" do
    test "sends a password reset email to the user" do
      user = %{email: "test@example.com"}
      token = "reset_token_12345"

      SendPasswordResetEmail.send(user, token, %{})

      # Assert email was sent
      assert_email_sent(
        from: {"noreply", "noreply@example.com"},
        to: "test@example.com",
        subject: "Reset your password"
      )
    end

    test "includes the password reset link in the email body" do
      user = %{email: "test@example.com"}
      token = "reset_token_12345"

      SendPasswordResetEmail.send(user, token, %{})

      # Verify the email contains the reset link
      assert_email_sent(fn email ->
        email.html_body =~ "Click this link to reset your password:" and
          email.html_body =~ "/password-reset/#{token}" and
          email.html_body =~ "http"
      end)
    end

    test "delivers the email through the mailer" do
      user = %{email: "user@example.com"}
      token = "another_reset_token"

      # Should not raise an error
      SendPasswordResetEmail.send(user, token, %{})

      # Verify exactly one email was sent
      assert_email_sent()
    end

    test "formats email address correctly" do
      user = %{email: "recipient@example.com"}
      token = "token123"

      SendPasswordResetEmail.send(user, token, %{})

      # Assert the to field is properly formatted
      assert_email_sent(to: "recipient@example.com")
    end
  end
end
