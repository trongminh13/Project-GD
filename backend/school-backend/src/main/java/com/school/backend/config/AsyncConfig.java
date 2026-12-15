package com.school.backend.config;

import lombok.extern.slf4j.Slf4j;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableAsync;
import org.springframework.scheduling.concurrent.ThreadPoolTaskExecutor;

import java.util.concurrent.Executor;
import java.util.concurrent.Semaphore;
import java.util.concurrent.ThreadPoolExecutor;

@Slf4j
@Configuration
@EnableAsync
public class AsyncConfig {

    @Bean(name = "pdfRenderExecutor")
    public Executor pdfRenderExecutor() {
        ThreadPoolTaskExecutor executor = new ThreadPoolTaskExecutor();
        executor.setCorePoolSize(2);
        executor.setMaxPoolSize(4);
        executor.setQueueCapacity(100);
        executor.setThreadNamePrefix("pdf-render-");
        executor.setRejectedExecutionHandler(new ThreadPoolExecutor.CallerRunsPolicy());
        executor.initialize();
        return executor;
    }

    /**
     * Executor riêng cho tác vụ dọn blob GCS/local ở nền sau khi xóa DB.
     * Không dùng CallerRunsPolicy để tránh đẩy tác vụ mạng chậm ngược về luồng HTTP.
     */
    @Bean(name = "gcsCleanupExecutor")
    public Executor gcsCleanupExecutor() {
        ThreadPoolTaskExecutor executor = new ThreadPoolTaskExecutor();
        executor.setCorePoolSize(2);
        executor.setMaxPoolSize(4);
        executor.setQueueCapacity(100);
        executor.setThreadNamePrefix("gcs-cleanup-");
        executor.setRejectedExecutionHandler((runnable, pool) ->
                log.error("[GcsCleanup] Hàng đợi gcsCleanupExecutor đã đầy (active={}, queue={}), từ chối tác vụ dọn blob để bảo vệ luồng HTTP.",
                        pool.getActiveCount(), pool.getQueue().size()));
        executor.initialize();
        return executor;
    }

    /**
     * Semaphore điều tiết tải render toàn cục (tối đa 4 render tác vụ nặng cùng lúc)
     * Dùng chung cho cả PdfPreRenderJob và MaterialPageService fallback.
     */
    @Bean(name = "pdfRenderSemaphore")
    public Semaphore pdfRenderSemaphore() {
        return new Semaphore(4, true);
    }
}
