#include <fstream>
#include <iostream>
#include <map>
#include <regex>
#include <stdexcept>
#include <string>
#include <sstream>

using Manifest = std::map<std::string, std::string>;

static bool validName(const std::string& s) {
    static const std::regex pattern("[a-z0-9][a-z0-9._-]{0,127}");
    return std::regex_match(s, pattern);
}

static Manifest readManifest(const std::string& path) {
    std::ifstream in(path);
    if (!in) throw std::runtime_error("cannot open manifest");
    Manifest m;
    std::string line;
    std::size_t bytes = 0;
    while (std::getline(in, line)) {
        bytes += line.size() + 1;
        if (bytes > 65536) throw std::runtime_error("manifest too large");
        if (line.empty()) continue;
        auto p = line.find('=');
        if (p == std::string::npos || p == 0)
            throw std::runtime_error("invalid manifest line");
        auto key = line.substr(0,p);
        auto value = line.substr(p+1);
        if (value.find_first_of("\r\n\t") != std::string::npos ||
            value.find('\0') != std::string::npos)
            throw std::runtime_error("invalid metadata");
        if (!m.emplace(key,value).second)
            throw std::runtime_error("duplicate manifest key");
    }
    for (const auto* key : {"format","name","version","architecture","license","depends"})
        if (!m.count(key)) throw std::runtime_error(std::string("missing field: ")+key);
    if (m.size()!=6 || m.at("format")!="1" || !validName(m.at("name")))
        throw std::runtime_error("invalid format or package name");
    if (!std::regex_match(m.at("version"),std::regex("[A-Za-z0-9][A-Za-z0-9.+_-]{0,127}")))
        throw std::runtime_error("invalid version");
    if (m.at("architecture")!="x86_64" && m.at("architecture")!="noarch")
        throw std::runtime_error("unsupported architecture");
    if (m.at("license").empty()) throw std::runtime_error("missing license");
    const auto& deps=m.at("depends");
    if (!deps.empty()) {
        std::istringstream stream(deps);
        std::string dep;
        while (std::getline(stream,dep,','))
            if (!validName(dep) || dep==m.at("name"))
                throw std::runtime_error("invalid dependency");
        if (deps.back()==',') throw std::runtime_error("empty dependency");
    }
    return m;
}

int main(int argc,char** argv) {
    try {
        if (argc==2 && std::string(argv[1])=="--version") {
            std::cout<<"cdpkg 0.0.4-dev\n";
            return 0;
        }
        if (argc==3 && (std::string(argv[1])=="inspect-manifest" ||
                        std::string(argv[1])=="validate-manifest")) {
            auto m=readManifest(argv[2]);
            if (std::string(argv[1])=="inspect-manifest")
                for (const auto& entry:m) std::cout<<entry.first<<"="<<entry.second<<"\n";
            else std::cout<<"CDPKG_MANIFEST_OK\n";
            return 0;
        }
        std::cerr<<"Usage: cdpkg --version | inspect-manifest FILE | validate-manifest FILE\n";
        return 2;
    } catch (const std::exception& e) {
        std::cerr<<"cdpkg: "<<e.what()<<"\n";
        return 1;
    }
}
