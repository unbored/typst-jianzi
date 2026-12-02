set(JIANZI_FALLBACK_FONTS_DEFAULT
  "Noto Serif CJK SC;Noto Serif CJK TC;Songti SC;Songti TC;SimSun"
  CACHE STRING "Fallback fonts for styles without a dedicated list")
set(JIANZI_FALLBACK_FONTS_kai
  "Kaiti TC;Kaiti SC;STKaiti;KaiTi"
  CACHE STRING "Default fallback fonts for the kai library")
set(JIANZI_FALLBACK_FONTS_song
  "Noto Serif CJK KR;Source Han Serif K;Noto Serif CJK TC;Source Han Serif TC;Noto Serif CJK SC;Source Han Serif SC;Songti TC;Songti SC;STSong;SimSun"
  CACHE STRING "Default fallback fonts for the song library")

function(jianzi_style_fonts style output)
  set(font_variable "JIANZI_FALLBACK_FONTS_${style}")
  if(NOT DEFINED ${font_variable})
    set(font_variable JIANZI_FALLBACK_FONTS_DEFAULT)
  endif()
  if("${${font_variable}}" STREQUAL "")
    message(FATAL_ERROR "${font_variable} must contain at least one font")
  endif()
  set(entry "  \"${style}\": (\n")
  foreach(font IN LISTS ${font_variable})
    string(STRIP "${font}" trimmed_font)
    if(trimmed_font STREQUAL "")
      message(FATAL_ERROR "${font_variable} contains an empty font name")
    endif()
    string(REPLACE "\\" "\\\\" escaped_font "${font}")
    string(REPLACE "\"" "\\\"" escaped_font "${escaped_font}")
    string(REPLACE "\n" "\\n" escaped_font "${escaped_font}")
    string(REPLACE "\r" "\\r" escaped_font "${escaped_font}")
    string(REPLACE "\t" "\\t" escaped_font "${escaped_font}")
    string(APPEND entry "    \"${escaped_font}\",\n")
  endforeach()
  string(APPEND entry "  ),\n")
  set(${output} "${entry}" PARENT_SCOPE)
endfunction()
