package com.sanyzrn.nex;

import android.text.Layout;
import android.text.SpannableString;
import android.text.Spanned;
import android.text.style.AlignmentSpan;

/** Use Android's template and align each paragraph to its own reading direction. */
public final class NexNotificationText {
    private NexNotificationText() {}

    public static CharSequence line(String text) {
        return aligned(text.trim().replace('\n', ' ').replace('\r', ' '));
    }

    static CharSequence aligned(String text) {
        if (text.isEmpty()) return "";
        SpannableString result = new SpannableString(text);
        result.setSpan(new AlignmentSpan.Standard(Layout.Alignment.ALIGN_NORMAL),
            0, result.length(), Spanned.SPAN_PARAGRAPH);
        return result;
    }
}
