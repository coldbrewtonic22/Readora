package com.readora.app

import java.io.StringReader
import org.xmlpull.v1.XmlPullParser
import org.xmlpull.v1.XmlPullParserFactory

object LibrivoxRss {
    fun parse(xml: String): List<Map<String, String?>> {
        val parser = XmlPullParserFactory.newInstance().apply {
            isNamespaceAware = true
        }.newPullParser()
        if (parser.getFeature(XmlPullParser.FEATURE_PROCESS_DOCDECL)) {
            parser.setFeature(XmlPullParser.FEATURE_PROCESS_DOCDECL, false)
        }
        parser.setInput(StringReader(xml))
        val tracks = mutableListOf<Map<String, String?>>()
        var itemDepth = -1
        var title: String? = null
        var duration: String? = null
        var url: String? = null
        var event = parser.eventType
        while (event != XmlPullParser.END_DOCUMENT) {
            when (event) {
                XmlPullParser.START_TAG -> {
                    if (parser.name == "item" && itemDepth == -1) {
                        itemDepth = parser.depth
                        title = null
                        duration = null
                        url = null
                    } else if (itemDepth != -1 && parser.depth == itemDepth + 1) {
                        when (parser.name) {
                            "title" -> title = parser.nextText()
                            "duration" -> duration = parser.nextText()
                            "enclosure" -> {
                                val type = parser.getAttributeValue(null, "type")
                                if (type == null || type.startsWith("audio/")) {
                                    url = url ?: parser.getAttributeValue(null, "url")
                                }
                            }
                        }
                    }
                }
                XmlPullParser.END_TAG -> if (parser.depth == itemDepth) {
                    if (url != null) tracks.add(mapOf("title" to title, "url" to url, "duration" to duration))
                    if (tracks.size > 500) return emptyList()
                    itemDepth = -1
                }
            }
            event = parser.next()
        }
        return tracks
    }
}