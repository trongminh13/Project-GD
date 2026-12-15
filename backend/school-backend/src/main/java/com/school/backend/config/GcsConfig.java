package com.school.backend.config;

import com.google.auth.oauth2.GoogleCredentials;
import com.google.cloud.storage.Storage;
import com.google.cloud.storage.StorageOptions;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.util.StringUtils;

import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.nio.file.Files;
import java.nio.file.Path;

@Configuration
@ConditionalOnProperty(name = "gcp.storage.enabled", havingValue = "true")
public class GcsConfig {

    @Value("${gcp.storage.project-id:}")
    private String projectId;

    @Value("${gcp.storage.credentials-location:}")
    private String credentialsLocation;

    @Bean
    public GoogleCredentials gcpCredentials() throws IOException {
        if (StringUtils.hasText(credentialsLocation)) {
            String trimmed = credentialsLocation.trim();
            if (trimmed.startsWith("classpath:")) {
                throw new IllegalStateException(
                        "Không được đặt GCP credentials trong classpath để tránh đóng gói vào JAR.");
            }
            Path path = trimmed.startsWith("file:")
                    ? Path.of(URI.create(trimmed))
                    : Path.of(trimmed);
            try (InputStream is = Files.newInputStream(path)) {
                return GoogleCredentials.fromStream(is);
            }
        }
        return GoogleCredentials.getApplicationDefault();
    }

    @Bean
    public Storage googleCloudStorage(GoogleCredentials credentials) {
        StorageOptions.Builder builder = StorageOptions.newBuilder().setCredentials(credentials);
        if (StringUtils.hasText(projectId)) {
            builder.setProjectId(projectId.trim());
        }
        return builder.build().getService();
    }
}
