package io.justtrack.godot;

import io.justtrack.Callback;

/** Avoids Kotlin's non-null parameter check when the SDK resolves Void with null. */
public abstract class VoidCallback implements Callback<Void> {
    @Override
    public final void resolve(Void response) {
        resolveVoid();
    }

    public abstract void resolveVoid();
}
