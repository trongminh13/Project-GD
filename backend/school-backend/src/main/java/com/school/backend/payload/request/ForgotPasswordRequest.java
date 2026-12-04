package com.school.backend.payload.request;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

@Data
public class ForgotPasswordRequest {
    @NotBlank(message = "Vui lòng nhập tên đăng nhập, mã học sinh hoặc số điện thoại.")
    private String usernameOrPhone;
}
