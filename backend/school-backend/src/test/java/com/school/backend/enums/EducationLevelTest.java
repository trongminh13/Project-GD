package com.school.backend.enums;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

class EducationLevelTest {

    @Test
    void fromGrade_extractsLeadingNumberWithoutConcatenatingSectionDigits() {
        assertEquals(EducationLevel.PRIMARY, EducationLevel.fromGrade("1"));
        assertEquals(EducationLevel.PRIMARY, EducationLevel.fromGrade("3A1"));
        assertEquals(EducationLevel.PRIMARY, EducationLevel.fromGrade("5B2"));

        assertEquals(EducationLevel.SECONDARY, EducationLevel.fromGrade("6"));
        assertEquals(EducationLevel.SECONDARY, EducationLevel.fromGrade("6A1"));
        assertEquals(EducationLevel.SECONDARY, EducationLevel.fromGrade("9C3"));

        assertEquals(EducationLevel.HIGH_SCHOOL, EducationLevel.fromGrade("10"));
        assertEquals(EducationLevel.HIGH_SCHOOL, EducationLevel.fromGrade("10-A1"));
        assertEquals(EducationLevel.HIGH_SCHOOL, EducationLevel.fromGrade("12A2"));
    }

    @Test
    void storageFolderHelpers_mapAndNormalizeSafely() {
        assertEquals("primary", EducationLevel.PRIMARY.toStorageFolder());
        assertEquals("secondary", EducationLevel.SECONDARY.toStorageFolder());
        assertEquals("high_school", EducationLevel.HIGH_SCHOOL.toStorageFolder());

        assertEquals("high_school", EducationLevel.normalizeStorageFolder(" HIGH_SCHOOL "));
        assertNull(EducationLevel.normalizeStorageFolder("../primary"));
        assertNull(EducationLevel.normalizeStorageFolder("high school"));
    }
}
