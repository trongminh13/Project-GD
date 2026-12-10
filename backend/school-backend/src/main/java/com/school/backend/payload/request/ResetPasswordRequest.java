package com.school.backend.payload.request;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import lombok.Data;

@Data
public class ResetPasswordRequest {
    @NotBlank(message = "Vui lòng nhập tên đăng nhập, mã học sinh hoặc số điện thoại.")
    private String usernameOrPhone;

    @NotBlank(message = "Vui lòng nhập mã OTP.")
    @Pattern(regexp = "\\d{6}", message = "Mã OTP phải gồm đúng 6 chữ số.")
    private String otp;

    @NotBlank(message = "Vui lòng nhập mật khẩu mới.")
    private String newPassword;
}
