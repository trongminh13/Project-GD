package com.school.backend.repository;

import com.school.backend.entity.ConsultationRequest;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

@Repository
public interface ConsultationRequestRepository extends JpaRepository<ConsultationRequest, Long> {
    Page<ConsultationRequest> findByStatusOrderByCreatedAtDesc(String status, Pageable pageable);

    Page<ConsultationRequest> findAllByOrderByCreatedAtDesc(Pageable pageable);
}
