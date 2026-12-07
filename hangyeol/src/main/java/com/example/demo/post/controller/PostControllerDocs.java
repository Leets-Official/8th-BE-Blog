package com.example.demo.post.controller;

import com.example.demo.global.apiPayload.ApiResponse;
import com.example.demo.post.dto.PostReqDTO;
import com.example.demo.post.dto.PostResDTO;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

@Tag(name = "Post", description = "게시글 API")
public interface PostControllerDocs {

    @Operation(summary = "게시글 단건 조회")
    ApiResponse<PostResDTO.PostGetResponse> getPost(Long postId);

    @Operation(summary = "게시글 작성")
    ApiResponse<PostResDTO.PostCreateResponse> createPost(PostReqDTO.PostCreateRequest request);

    @Operation(summary = "게시글 수정")
    ApiResponse<PostResDTO.PostUpdateResponse> updatePost(
            Long postId, PostReqDTO.PostUpdateRequest request);

    @Operation(summary = "게시글 삭제")
    ApiResponse<PostResDTO.PostDeleteResponse> deletePost(
            Long postId, PostReqDTO.PostDeletePost request);

    @Operation(summary = "게시글 목록 조회")
    ApiResponse<PostResDTO.PostGetListResponse> getPostList();
}
