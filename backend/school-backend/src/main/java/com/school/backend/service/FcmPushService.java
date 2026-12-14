package com.school.backend.service;

import com.google.auth.oauth2.GoogleCredentials;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.util.StringUtils;

import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.List;

@Service
public class FcmPushService {

    private static final Logger log = LoggerFactory.getLogger(FcmPushService.class);
    private static final String FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging";

    @Value("${fcm.enabled:false}")
    private boolean fcmEnabled;

    @Value("${fcm.project-id:}")
    private String projectId;

    @Value("${fcm.credentials-location:}")
    private String credentialsLocation;

    private final HttpClient httpClient = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(10))
            .build();

    public boolean isEnabled() {
        return fcmEnabled && StringUtils.hasText(projectId);
    }

    public boolean sendRawMessageJson(String messageJson) {
        if (!isEnabled()) {
            return false;
        }
        try {
            GoogleCredentials credentials = resolveCredentials();
            credentials.refreshIfExpired();
            String accessToken = credentials.getAccessToken().getTokenValue();

            String body = "{\"message\":" + messageJson + "}";
            URI endpoint = URI.create(
                    "https://fcm.googleapis.com/v1/projects/" + projectId.trim() + "/messages:send"
            );

            HttpRequest request = HttpRequest.newBuilder(endpoint)
                    .timeout(Duration.ofSeconds(10))
                    .header("Authorization", "Bearer " + accessToken)
                    .header("Content-Type", "application/json; charset=UTF-8")
                    .POST(HttpRequest.BodyPublishers.ofString(body))
                    .build();

            HttpResponse<String> response = httpClient.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() >= 200 && response.statusCode() < 300) {
                return true;
            }
            log.warn("FCM HTTP v1 trả mã {}: {}", response.statusCode(), response.body());
            return false;
        } catch (Exception ex) {
            log.warn("Không thể gửi FCM push: {}", ex.getMessage());
            return false;
        }
    }

    private GoogleCredentials resolveCredentials() throws Exception {
        GoogleCredentials base;
        if (StringUtils.hasText(credentialsLocation)) {
            if (credentialsLocation.startsWith("classpath:")) {
                throw new IllegalStateException("Không đặt FCM credentials trong classpath.");
            }
            Path path = Path.of(URI.create(
                    credentialsLocation.startsWith("file:")
                            ? credentialsLocation
                            : "file://" + credentialsLocation
            ));
            try (InputStream is = Files.newInputStream(path)) {
                base = GoogleCredentials.fromStream(is);
            }
        } else {
            base = GoogleCredentials.getApplicationDefault();
        }
        return base.createScoped(List.of(FCM_SCOPE));
    }
}
