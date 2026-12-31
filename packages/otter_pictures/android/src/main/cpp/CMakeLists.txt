cmake_minimum_required(VERSION 3.22)
project(otter_pictures C)

add_library(otter_pictures SHARED pictures.c)
target_compile_options(otter_pictures PRIVATE -O3 -Wall -Wextra -Werror -fvisibility=hidden)
target_link_libraries(otter_pictures android)
# Phones with 16 KB pages.
target_link_options(otter_pictures PRIVATE -Wl,-z,max-page-size=16384)
