package com.school.backend.payload.request;

import com.school.backend.enums.AttendanceStatus;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.time.LocalDate;

/**
 * DTO nhận dữ liệu điểm danh đơn lẻ, chỉ cho phép các trường hợp lệ (chống Mass Assignment).
 */
@Data
public class AttendanceMarkRequest {

    @NotNull(message = "studentId không được để trống")
    private Long studentId;

    private LocalDate date;

    @NotNull(message = "status không được để trống")
    private AttendanceStatus status;
}
