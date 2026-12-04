package com.school.backend.controller;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Profile;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.RestTemplate;
import org.springframework.web.util.UriComponentsBuilder;

import java.net.URI;

@RestController
@Profile({"dev", "local"})
@RequestMapping("/api/test")
public class DebugController {

    @Value("${school.app.fast2smsKey}")
    private String apiKey;

    @GetMapping("/sms")
    @PreAuthorize("hasAuthority('ADMIN')")
    public ResponseEntity<?> testSms(@RequestParam String phone, @RequestParam String otp) {
        try {
            URI uri = UriComponentsBuilder
                    .fromUriString("https://www.fast2sms.com/dev/bulkV2")
                    .queryParam("authorization", apiKey)
                    .queryParam("variables_values", otp)
                    .queryParam("route", "otp")
                    .queryParam("numbers", phone)
                    .build()
                    .encode()
                    .toUri();

            RestTemplate restTemplate = new RestTemplate();
            String response = restTemplate.getForObject(uri, String.class);
            return ResponseEntity.ok("Fast2SMS Response: " + response);

        } catch (Exception e) {
            return ResponseEntity.badRequest().body("Error sending test SMS.");
        }
    }
}
