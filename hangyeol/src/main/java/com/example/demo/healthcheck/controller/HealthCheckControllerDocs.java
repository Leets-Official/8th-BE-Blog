package com.example.demo.healthcheck.controller;

import com.example.demo.healthcheck.dto.HealthCheckDto;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

@Tag(name = "HealthCheck", description = "서버 상태 확인 API")
public interface HealthCheckControllerDocs {

    @Operation(summary = "서버 동작 확인")
    String isWorking();

    @Operation(summary = "문자열 반복")
    HealthCheckDto.RepeatStringResponse repeat(HealthCheckDto.RepeatStringRequest text);
}
