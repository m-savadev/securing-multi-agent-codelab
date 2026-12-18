    except Exception as e:
        # Fail closed: no guard, no entry
        logger.error(f"Model Armor check failed: {e}")
        raise HTTPException(
            status_code=503,
            detail="Safety check unavailable. Please try again shortly.",
        )
