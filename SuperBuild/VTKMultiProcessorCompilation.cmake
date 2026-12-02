# Included by VTK's project() through CMAKE_PROJECT_VTK_INCLUDE (see the top-level
# CMakeLists.txt). VTK declares CMAKE_CXX_MP_FLAG after project(), in
# CMake/vtkCompilerPlatformFlags.cmake, and adds /MP<N> to its compiler flags when
# it is ON. FORCE keeps VTK's cache in step with AksaratorApp_VTK_MSVC_MP, so
# turning the option off also removes /MP.
if(MSVC)
  set(CMAKE_CXX_MP_FLAG "${AksaratorApp_VTK_MSVC_MP}" CACHE BOOL "Build with /MP flag enabled" FORCE)
endif()
