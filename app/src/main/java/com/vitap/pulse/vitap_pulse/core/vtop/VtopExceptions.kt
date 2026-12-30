package com.vitap.pulse.vitap_pulse.core.vtop

sealed class VtopException(message: String) : Exception(message)

class VtopSessionExpiredException(
    message: String = "VTOP session has expired.",
) : VtopException(message)

class VtopInvalidCredentialsException(
    message: String = "Invalid username or password.",
) : VtopException(message)

class VtopLoginOtpRequiredException(
    message: String = "2FA OTP is required for this login.",
) : VtopException(message)

class VtopOtpExpiredException(
    message: String = "OTP has expired. Please request a new code.",
) : VtopException(message)

class VtopHumanVerificationRequiredException(
    message: String = "Human verification required on VTOP.",
) : VtopException(message)

class VtopAuthenticationException(message: String) : VtopException(message)

class VtopParseException(message: String) : VtopException(message)

class VtopNetworkException(message: String) : VtopException(message)
