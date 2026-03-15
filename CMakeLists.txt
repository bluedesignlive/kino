cmake_minimum_required(VERSION 3.16)
project(kino VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

include(GNUInstallDirs)

find_package(Qt6 6.5 REQUIRED COMPONENTS Quick Qml OpenGL Sql)
find_package(PkgConfig REQUIRED)
pkg_check_modules(MPV REQUIRED IMPORTED_TARGET mpv)

add_executable(kino
    main.cpp
    src/mpvobject.h
    src/mpvobject.cpp
    src/watchhistory.h
    src/watchhistory.cpp
    resources.qrc
)

target_include_directories(kino PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)

target_compile_definitions(kino PRIVATE
    CHI_QML_PATH="${CMAKE_CURRENT_SOURCE_DIR}/../../qml"
)

target_link_libraries(kino PRIVATE
    Qt6::Quick Qt6::Qml Qt6::OpenGL Qt6::Sql PkgConfig::MPV
)

install(TARGETS kino RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES resources/kino.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES resources/kino.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
