package com.visualpathit.account.controller;

import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestMethod;
import org.springframework.web.bind.annotation.ResponseBody;

/**
 * Endpoint for the Kubernetes probes. It answers only after the Spring context
 * has started. It does not query the database, so a short database outage does
 * not make Kubernetes restart healthy Tomcat pods.
 */
@Controller
public class HealthController {

    @RequestMapping(value = "/health", method = RequestMethod.GET, produces = "text/plain")
    @ResponseBody
    public String health() {
        return "OK";
    }

    /** The image tag, so a release can be checked from outside the cluster. */
    @RequestMapping(value = "/version", method = RequestMethod.GET, produces = "text/plain")
    @ResponseBody
    public String version() {
        return String.valueOf(System.getenv("APP_VERSION"));
    }
}
