package com.sun.awt;

import java.awt.Color;
import java.awt.Shape;
import java.awt.Window;

/**
 * Bootclasspath shim that shadows the JDK's com.sun.awt.AWTUtilities.
 *
 * The OWON app decorates dialogs with uniform window opacity via
 * AWTUtilities.setWindowOpacity(...). On XWayland and minimal window managers
 * (Hyprland, sway, ...) uniform translucency (TRANSLUCENT) is unsupported, so
 * Window.setOpacity throws UnsupportedOperationException and aborts device init
 * ("TRANSLUCENT translucency is not supported"). No JDK version detects it as
 * supported in that environment.
 *
 * This replacement maps the three methods the app uses to the public Window API
 * and swallows the "not supported" errors, so these purely cosmetic effects
 * degrade gracefully (opaque, unshaped) instead of crashing startup. Loaded via
 * -Xbootclasspath/p: so it wins over the copy in rt.jar; the JDK itself never
 * calls this class, so shadowing it is safe.
 */
public final class AWTUtilities {

    private AWTUtilities() {}

    public static void setWindowOpacity(Window window, float opacity) {
        try {
            window.setOpacity(opacity);
        } catch (RuntimeException ignored) {
            // Uniform translucency unsupported on this display; leave opaque.
        }
    }

    public static void setWindowOpaque(Window window, boolean opaque) {
        try {
            if (opaque) {
                Color bg = window.getBackground();
                if (bg != null && bg.getAlpha() < 255) {
                    window.setBackground(new Color(bg.getRed(), bg.getGreen(), bg.getBlue(), 255));
                }
            } else {
                window.setBackground(new Color(0, 0, 0, 0));
            }
        } catch (RuntimeException ignored) {
            // Per-pixel translucency unsupported; leave the window opaque.
        }
    }

    public static void setWindowShape(Window window, Shape shape) {
        try {
            window.setShape(shape);
        } catch (RuntimeException ignored) {
            // Shaping unsupported; leave the window rectangular.
        }
    }
}
