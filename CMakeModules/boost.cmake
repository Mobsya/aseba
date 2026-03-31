set(MOBSYA_BOOST_VERSION "1.90.0")
string(REPLACE "." "_" MOBSYA_BOOST_VERSION_UNDERSCORES "${MOBSYA_BOOST_VERSION}")

if (NOT BUILD_SHARED_LIBS)
    set(Boost_USE_STATIC_LIBS   ON)
endif()
find_package(Boost ${MOBSYA_BOOST_VERSION} COMPONENTS chrono system filesystem thread regex date_time program_options)
add_definitions(-DBOOST_ALL_NO_LIB)
if(WIN32)
    add_definitions(-DBOOST_USE_WINDOWS_H)
endif()
if(NOT WIN32 AND NOT Boost_FOUND)
    include( ExternalProject )
    set( boost_URL "https://archives.boost.io/release/${MOBSYA_BOOST_VERSION}/source/boost_${MOBSYA_BOOST_VERSION_UNDERSCORES}.tar.gz" )
    set( boost_SHA256 "5e93d582aff26868d581a52ae78c7d8edf3f3064742c6e77901a1f18a437eea9" )
    set( boost_bootstrap ./bootstrap.sh)
    set( boost_b2 ./b2 )
    set( boost_INSTALL ${CMAKE_BINARY_DIR}/third_party/boost )
    set( boost_INCLUDE_DIR ${boost_INSTALL}/include )
    set( boost_LIB_DIR ${boost_INSTALL}/lib )

    set( boost_LIBRARY_SUFFIX .a )
    set( boost_B2_RUNTIME_LINK runtime-link=static )
    set( boost_B2_TOOLSET )
    set( boost_B2_LINKFLAGS )
    if(APPLE)
        set( boost_B2_TOOLSET toolset=clang )
        set( boost_B2_RUNTIME_LINK )
        set( boost_B2_LINKFLAGS linkflags=-stdlib=libc++ )
    endif()

    ExternalProject_Add( external_boost
            PREFIX boost
            URL ${boost_URL}
            URL_HASH SHA256=${boost_SHA256}
            BUILD_IN_SOURCE 1
            CONFIGURE_COMMAND ${boost_bootstrap}
                --prefix=${boost_INSTALL}
            BUILD_COMMAND
            ${boost_b2} install ${boost_B2_TOOLSET} cxxflags=-fPIC\ -std=c++17\ -Wno-enum-constexpr-conversion\ -D_LIBCPP_ENABLE_CXX17_REMOVED_UNARY_BINARY_FUNCTION cflags=-fPIC ${boost_B2_LINKFLAGS} link=static variant=release threading=multi ${boost_B2_RUNTIME_LINK}
                --with-chrono --with-system --with-thread --with-date_time --with-regex --with-serialization --with-program_options --with-filesystem
            INSTALL_COMMAND ""
            INSTALL_DIR ${boost_INSTALL}

            BUILD_BYPRODUCTS
                    ${boost_LIB_DIR}/libboost_chrono${boost_LIBRARY_SUFFIX}
                    ${boost_LIB_DIR}/libboost_date_time${boost_LIBRARY_SUFFIX}
                    ${boost_LIB_DIR}/libboost_program_options${boost_LIBRARY_SUFFIX}
                    ${boost_LIB_DIR}/libboost_filesystem${boost_LIBRARY_SUFFIX}
                    ${boost_LIB_DIR}/libboost_regex${boost_LIBRARY_SUFFIX}
                    ${boost_LIB_DIR}/libboost_thread${boost_LIBRARY_SUFFIX}
                    ${boost_LIB_DIR}/libboost_serialization${boost_LIBRARY_SUFFIX}
            )

    file(MAKE_DIRECTORY ${boost_INCLUDE_DIR})

    add_library(  Boost::boost STATIC IMPORTED )
    set_property( TARGET Boost::boost PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::boost external_boost )

    add_library(  Boost::chrono STATIC IMPORTED )
    set_property( TARGET Boost::chrono PROPERTY IMPORTED_LOCATION ${boost_LIB_DIR}/libboost_chrono${boost_LIBRARY_SUFFIX} )
    set_property( TARGET Boost::chrono PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::chrono external_boost )

    add_library( Boost::date_time STATIC IMPORTED )
    set_property( TARGET Boost::date_time PROPERTY IMPORTED_LOCATION ${boost_LIB_DIR}/libboost_date_time${boost_LIBRARY_SUFFIX} )
    set_property( TARGET Boost::date_time PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::date_time external_boost )

    add_library( Boost::system INTERFACE IMPORTED )
    set_property( TARGET Boost::system PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::system external_boost )

    add_library( Boost::filesystem STATIC IMPORTED )
    set_property( TARGET Boost::filesystem PROPERTY IMPORTED_LOCATION ${boost_LIB_DIR}/libboost_filesystem${boost_LIBRARY_SUFFIX} )
    set_property( TARGET Boost::filesystem PROPERTY INTERFACE_LINK_LIBRARIES Boost::system )
    set_property( TARGET Boost::filesystem PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::filesystem external_boost )

    add_library( Boost::program_options STATIC IMPORTED )
    add_dependencies( Boost::program_options external_boost )
    set_property( TARGET Boost::program_options PROPERTY IMPORTED_LOCATION ${boost_LIB_DIR}/libboost_program_options${boost_LIBRARY_SUFFIX} )
    set_property( TARGET Boost::program_options PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )


    add_library( Boost::regex STATIC IMPORTED )
    set_property( TARGET Boost::regex PROPERTY IMPORTED_LOCATION ${boost_LIB_DIR}/libboost_regex${boost_LIBRARY_SUFFIX} )
    set_property( TARGET Boost::regex PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::regex external_boost )

    add_library( Boost::thread STATIC IMPORTED )
    set_property( TARGET Boost::thread PROPERTY IMPORTED_LOCATION ${boost_LIB_DIR}/libboost_thread${boost_LIBRARY_SUFFIX} )
    set_property( TARGET Boost::thread PROPERTY INTERFACE_LINK_LIBRARIES Boost::system Threads::Threads )
    set_property( TARGET Boost::thread PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::thread external_boost )

    add_library( Boost::serialization STATIC IMPORTED )
    set_property( TARGET Boost::serialization PROPERTY IMPORTED_LOCATION ${boost_LIB_DIR}/libboost_serialization${boost_LIBRARY_SUFFIX} )
    set_property( TARGET Boost::serialization PROPERTY INTERFACE_INCLUDE_DIRECTORIES ${boost_INCLUDE_DIR} )
    add_dependencies( Boost::serialization external_boost )
endif()

add_library(Boost::asio IMPORTED INTERFACE)
set_property(TARGET Boost::asio PROPERTY INTERFACE_LINK_LIBRARIES Boost::system Boost::regex)
add_library( Boost::beast IMPORTED INTERFACE)
set_property(TARGET Boost::beast PROPERTY INTERFACE_LINK_LIBRARIES Boost::asio)
