package com.school.backend.security;

import com.school.backend.controller.DebugController;
import com.school.backend.controller.ProfileController;
import com.school.backend.entity.Parent;
import com.school.backend.entity.User;
import com.school.backend.enums.Role;
import com.school.backend.payload.dto.ProfileDto;
import com.school.backend.repository.ParentRepository;
import com.school.backend.repository.TeacherRepository;
import com.school.backend.repository.UserRepository;
import com.school.backend.security.services.UserDetailsImpl;
import com.school.backend.util.DataSeeder;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;

import java.util.List;
import java.util.Optional;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class ProfileAndDevExposureSecurityTest {

    @Mock
    private UserRepository userRepository;
    @Mock
    private ParentRepository parentRepository;
    @Mock
    private TeacherRepository teacherRepository;
    @InjectMocks
    private ProfileController profileController;

    @AfterEach
    void tearDown() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void dataSeederAndDebugController_areRestrictedToDevAndLocalProfiles() {
        Profile seederProfile = DataSeeder.class.getAnnotation(Profile.class);
        assertNotNull(seederProfile);
        assertEquals(List.of("dev", "local"), List.of(seederProfile.value()));

        Profile debugProfile = DebugController.class.getAnnotation(Profile.class);
        assertNotNull(debugProfile);
        assertEquals(List.of("dev", "local"), List.of(debugProfile.value()));
    }

    @Test
    void profileController_rejectsUnverifiedPhoneChangeForParent() {
        User user = new User();
        user.setId(10L);
        user.setUsername("0901111111");
        user.setRole(Role.PARENT);

        Parent parent = new Parent();
        parent.setId(20L);
        parent.setUser(user);
        parent.setPhone("0901111111");
        parent.setName("Phụ huynh A");

        var principal = new UserDetailsImpl(
                10L, "0901111111", "pwd", false,
                List.of(new SimpleGrantedAuthority("PARENT")));
        SecurityContextHolder.getContext().setAuthentication(
                new UsernamePasswordAuthenticationToken(principal, null, principal.getAuthorities()));

        when(userRepository.findById(10L)).thenReturn(Optional.of(user));
        when(parentRepository.findByUserId(10L)).thenReturn(Optional.of(parent));

        ProfileDto dto = new ProfileDto();
        dto.setName("Tên mới");
        dto.setPhone("0999999999"); // Đổi sang SĐT khác không có OTP

        ResponseEntity<?> res = profileController.updateProfile(dto);
        assertEquals(HttpStatus.BAD_REQUEST, res.getStatusCode());
        assertEquals("0901111111", parent.getPhone());
        assertEquals("0901111111", user.getUsername());
        verify(userRepository, never()).save(any());
        verify(parentRepository, never()).save(any());
    }

    @Test
    void profileController_allowsParentNameAndAddressUpdateWhenPhoneUnchanged() {
        User user = new User();
        user.setId(10L);
        user.setUsername("0901111111");
        user.setRole(Role.PARENT);

        Parent parent = new Parent();
        parent.setId(20L);
        parent.setUser(user);
        parent.setPhone("0901111111");

        var principal = new UserDetailsImpl(
                10L, "0901111111", "pwd", false,
                List.of(new SimpleGrantedAuthority("PARENT")));
        SecurityContextHolder.getContext().setAuthentication(
                new UsernamePasswordAuthenticationToken(principal, null, principal.getAuthorities()));

        when(userRepository.findById(10L)).thenReturn(Optional.of(user));
        when(parentRepository.findByUserId(10L)).thenReturn(Optional.of(parent));

        ProfileDto dto = new ProfileDto();
        dto.setName("Phụ huynh Mới");
        dto.setPhone("0901111111");
        dto.setAddress("Hà Nội");

        ResponseEntity<?> res = profileController.updateProfile(dto);
        assertEquals(HttpStatus.OK, res.getStatusCode());
        assertEquals("Phụ huynh Mới", parent.getName());
        assertEquals("Hà Nội", parent.getAddress());
        verify(parentRepository).save(parent);
    }
}
