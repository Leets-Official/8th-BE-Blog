package com.example.demo.report.controller;

import com.example.demo.global.apiPayload.ApiResponse;
import com.example.demo.report.dto.ReportReqDTO;
import com.example.demo.report.dto.ReportResDTO;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

@Tag(name = "Report", description = "게시글·댓글 신고 API")
public interface ReportControllerDocs {

    @Operation(summary = "게시글 신고")
    ApiResponse<ReportResDTO.PostReportResponse> reportPost(
            Long postId, ReportReqDTO.PostReportRequest request);

    @Operation(summary = "댓글 신고")
    ApiResponse<ReportResDTO.CommentReportResponse> reportComment(
            Long commentId, ReportReqDTO.CommentReportRequest request);

    @Operation(summary = "게시글 신고 처리 상태 변경")
    ApiResponse<ReportResDTO.PostReportStatusResponse> updatePostReportStatus(
            Long postId, Long reporterId, ReportReqDTO.PostReportStatusRequest request);
}
