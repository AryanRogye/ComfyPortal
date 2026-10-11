//
//  UserWebsitePassword.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/11/26.
//

struct UserWebsitePassword: Hashable {
    public var host: String
    public var username: String?
    public var protectedPassword: String

    init(host: String, username: String?, protectedPassword: String) {
        self.host = host
        self.username = username
        self.protectedPassword = protectedPassword
    }
}
