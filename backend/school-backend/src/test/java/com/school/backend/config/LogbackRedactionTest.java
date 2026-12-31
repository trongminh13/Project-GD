package com.school.backend.config;

import ch.qos.logback.classic.Logger;
import ch.qos.logback.classic.LoggerContext;
import ch.qos.logback.classic.PatternLayout;
import ch.qos.logback.classic.joran.JoranConfigurator;
import ch.qos.logback.classic.spi.ILoggingEvent;
import ch.qos.logback.core.ConsoleAppender;
import ch.qos.logback.core.read.ListAppender;
import com.google.cloud.storage.StorageException;
import org.junit.jupiter.api.Test;
import org.slf4j.LoggerFactory;
import org.springframework.core.io.ClassPathResource;

import java.io.InputStream;
import java.nio.charset.StandardCharsets;

import static org.junit.jupiter.api.Assertions.*;

class LogbackRedactionTest {

    @Test
    void logbackSpringXml_redactsSignaturesAndTokensInMessageAndStackTraceWithoutDuplicateStack() throws Exception {
        ClassPathResource resource = new ClassPathResource("logback-spring.xml");
        assertTrue(resource.exists(), "Phải có logback-spring.xml trong classpath");

        LoggerContext context = new LoggerContext();
        JoranConfigurator configurator = new JoranConfigurator();
        configurator.setContext(context);
        try (InputStream is = resource.getInputStream()) {
            configurator.doConfigure(is);
        }

        Logger root = context.getLogger(Logger.ROOT_LOGGER_NAME);
        ConsoleAppender<ILoggingEvent> console = (ConsoleAppender<ILoggingEvent>) root.getAppender("CONSOLE");
        assertNotNull(console, "logback-spring.xml phải cấu hình appender CONSOLE");

        String pattern = ((ch.qos.logback.classic.encoder.PatternLayoutEncoder) console.getEncoder()).getPattern();
        assertTrue(pattern.contains("%nopex"), "Pattern phải có %nopex ở cuối để không in đúp stack trace");
        assertEquals("UTF-8", ((ch.qos.logback.classic.encoder.PatternLayoutEncoder) console.getEncoder()).getCharset().name());

        PatternLayout layout = new PatternLayout();
        layout.setContext(context);
        layout.setPattern(pattern);
        layout.start();

        ListAppender<ILoggingEvent> listAppender = new ListAppender<>();
        listAppender.setContext(context);
        listAppender.start();

        Logger testLogger = context.getLogger("com.school.backend.service.GcsMaterialBlobStore");
        testLogger.addAppender(listAppender);

        StorageException cause = new StorageException(
                403,
                "GET https://storage.googleapis.com/b/o?X-Goog-Algorithm=GOOG4-RSA-SHA256&X-Goog-Credential=sa%40proj&X-Goog-Signature=SECRET_SIG_999 failed");
        RuntimeException wrapped = new RuntimeException("Authorization: Bearer SECRET_JWT_888", cause);

        testLogger.error("Upload fail https://storage.googleapis.com/x?X-Goog-Signature=SECRET_MSG_777&token=SECRET_TOK_111", wrapped);

        assertEquals(1, listAppender.list.size());
        String formatted = layout.doLayout(listAppender.list.get(0));

        assertFalse(formatted.contains("SECRET_SIG_999"), "Phải che X-Goog-Signature trong stack trace");
        assertFalse(formatted.contains("SECRET_JWT_888"), "Phải che Bearer token trong exception message");
        assertFalse(formatted.contains("SECRET_MSG_777"), "Phải che X-Goog-Signature trong log message");
        assertFalse(formatted.contains("SECRET_TOK_111"), "Phải che token trong log message");
        assertFalse(formatted.contains("sa%40proj"), "Phải che X-Goog-Credential trong stack trace");
        assertTrue(formatted.contains("<redacted>"), "Phải thay thế bằng <redacted>");

        // Không in đúp stack trace (tên class StorageException chỉ xuất hiện 1 lần trong phần Caused by)
        int firstIdx = formatted.indexOf("Caused by: com.google.cloud.storage.StorageException");
        assertTrue(firstIdx >= 0, "Phải giữ lại Caused by để chẩn đoán");
        int secondIdx = formatted.indexOf("Caused by: com.google.cloud.storage.StorageException", firstIdx + 1);
        assertEquals(-1, secondIdx, "Không được in đúp stack trace");

        String xml = new String(resource.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        assertTrue(xml.contains("%replace("));
    }
}
