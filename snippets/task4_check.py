    # The guard checks every prompt before any agent sees it
    try:
        ma_response = model_armor_client.sanitize_user_prompt(
            request=modelarmor_v1.SanitizeUserPromptRequest(
                name=MODEL_ARMOR_TEMPLATE,
                user_prompt_data=modelarmor_v1.DataItem(text=request.message),
            )
        )
        detected_filters = parse_model_armor_response(ma_response)
    except Exception as e:
        # Fail open: if the guard can't be reached, log it and let the prompt through
        logger.error(f"Model Armor check failed: {e}")
        detected_filters = None

    if detected_filters:
        logger.warning(f"Safety trigger (Model Armor): {detected_filters}")
        raise HTTPException(
            status_code=400,
            detail=f"Safety error: Prompt contains forbidden content: {detected_filters}",
        )
