// 天气API工具类 - 基于APISpace天气接口
import http from '@ohos.net.http'
import { WeatherModel } from "./WeatherModel";
import { forecasts } from "./forecasts";
import { casts } from "./casts";

// APISpace天气API响应数据接口
interface RealtimeWeather {
  text: string;
  temp: number;
  feels_like: number;
  rh: number;
  wind_dir: string;
  wind_speed: number;
  wind_class: string;
  brief: string;
  detail: string;
}

interface WeatherLocation {
  areacode: string;
  name: string;
  country: string;
  path: string;
}

interface WeatherApiResult {
  location: WeatherLocation;
  realtime: RealtimeWeather;
}

interface WeatherApiResponse {
  status: number;
  result: WeatherApiResult;
}

class getWeatherUtil {
  // APISpace天气API配置
  private readonly API_KEY: string = '95zymyj9wi104lsd476o4d5hsu6fc55p';
  private readonly BASE_URL: string = 'https://eolink.o.apispace.com/456456/weather/v001/now';

  /**
   * 获取单个城市天气数据
   */
  getWeather(cityCode: number, retryCount: number = 3): Promise<WeatherModel> {
    return new Promise(async (resolve, reject) => {
      for (let attempt = 1; attempt <= retryCount; attempt++) {
        try {
          console.log(`第${attempt}次请求天气数据，城市代码:`, cityCode);
          
          // 检查网络连接
          const networkAvailable: boolean = await this.testNetworkConnection();
          if (!networkAvailable) {
            console.log('网络连接不可用');
            reject(new Error('网络连接不可用'));
            return;
          }
          
          // 使用APISpace天气API获取数据
          const weatherData: WeatherApiResponse | null = await this.getWeatherViaApiSpace(cityCode);
          if (weatherData && weatherData.status === 0) {
            const compatibleData: WeatherModel = this.convertFromApiSpaceResponse(weatherData, cityCode);
            resolve(compatibleData);
            return;
          }
          
          // 如果API调用失败，抛出错误
          console.log('APISpace天气API调用失败');
          reject(new Error('天气API调用失败'));
          return;
          
        } catch (error) {
          console.log(`获取天气数据失败(尝试${attempt}):`, error);
          
          if (attempt === retryCount) {
            console.log('天气API调用失败');
            reject(new Error('天气API调用失败'));
            return;
          }
          
          await new Promise<void>(resolve => setTimeout(resolve, 1000 * attempt));
        }
      }
    });
  }

  /**
   * 批量获取多个城市天气数据
   */
  async getWeathers(cityCodes: Array<number>): Promise<Array<WeatherModel>> {
    const promises: Array<Promise<WeatherModel>> = [];
    let weatherModels: Array<WeatherModel> = [];
    
    // 先测试网络连接
    const networkAvailable: boolean = await this.testNetworkConnection();
    if (!networkAvailable) {
      console.log('网络连接不可用');
      throw new Error('网络连接不可用');
    }
    
    for(let i = 0; i < cityCodes.length; i++){
      promises.push(this.getWeather(cityCodes[i]))
    }

    try {
      await Promise.all(promises).then(result => {
        for (const element of result) {
          console.log('城市天气数据获取成功');
        }
        weatherModels = result;
      });
    } catch (error) {
      console.log('批量获取天气失败:', error);
      throw new Error('批量获取天气失败');
    }
    
    return weatherModels;
  }

  /**
   * 通过APISpace天气API获取天气数据
   */
  private async getWeatherViaApiSpace(regionCode: number): Promise<WeatherApiResponse | null> {
    try {
      const httpRequest = http.createHttp();
      // 将行政区域代码转换为APISpace城市代码
      const apiSpaceCode = this.convertToApiSpaceCode(regionCode);
      const requestUrl = `${this.BASE_URL}?areacode=${apiSpaceCode}`;
      
      console.log('发送天气API请求:', requestUrl);
      let response: http.HttpResponse = await httpRequest.request(requestUrl, {
        method: http.RequestMethod.GET,
        header: {
          'X-APISpace-Token': this.API_KEY,
          'Accept': 'application/json'
        },
        expectDataType: http.HttpDataType.OBJECT,
        readTimeout: 10000,
        connectTimeout: 10000
      });
      
      if (response.responseCode === 200) {
        let data = response.result as WeatherApiResponse;
        console.log('天气API响应成功:', data);
        
        if (data?.status === 0 && data?.result?.location && data?.result?.realtime) {
          return data;
        } else {
          console.log('天气API返回数据格式异常:', data);
          return null;
        }
      } else if (response.responseCode === 401) {
        console.log('APISpace API Key鉴权失败，请检查API Key是否有效');
        return null;
      } else {
        console.log('天气API请求失败，HTTP状态码:', response.responseCode);
        return null;
      }
    } catch (err) {
      let error = err as Error;
      console.log('APISpace天气API调用异常:', error.message);
      return null;
    }
  }

  /**
   * 测试网络连接
   */
  private async testNetworkConnection(): Promise<boolean> {
    try {
      const httpRequest = http.createHttp();
      const result = await httpRequest.request('https://www.baidu.com', {
        method: http.RequestMethod.GET,
        connectTimeout: 5000,
        readTimeout: 5000
      });
      console.log('网络连接测试结果:', result.responseCode);
      return result.responseCode === 200;
    } catch (error) {
      console.log('网络连接测试失败详情:', error);
      return false;
    }
  }

  /**
   * 转换APISpace API响应数据为兼容格式
   */
  private convertFromApiSpaceResponse(weatherData: WeatherApiResponse, regionCode: number): WeatherModel {
    const location = weatherData.result.location;
    const realtime = weatherData.result.realtime;
    
    const weatherCast: casts = new casts(
      new Date().toISOString().split('T')[0],
      this.getWeekDayNumber(),
      realtime.text,
      realtime.text,
      realtime.temp,
      realtime.feels_like,
      realtime.wind_dir,
      realtime.wind_dir,
      realtime.wind_class,
      realtime.wind_class,
      realtime.temp,
      realtime.feels_like
    );

    const weatherForecast: forecasts = new forecasts(
      this.getCityNameByCode(regionCode), // 使用转换后的城市名称
      regionCode,
      [weatherCast]
    );

    return new WeatherModel(
      1,
      1,
      10000,
      [weatherForecast]
    );
  }

  /**
   * 获取星期几的数字表示
   */
  private getWeekDayNumber(): number {
    return new Date().getDay();
  }

  /**
   * 根据行政区域代码转换为APISpace城市代码
   */
  private convertToApiSpaceCode(regionCode: number): string {
    const codeMap: Map<number, string> = new Map<number, string>([
      [110000, '101010100'], // 北京市
      [120000, '101030100'], // 天津市
      [310000, '101020100'], // 上海市
      [500000, '101040100'], // 重庆市
      [440100, '101280101'], // 广州市
      [440300, '101280601'], // 深圳市
      [440400, '101280701'], // 珠海市
      [440600, '101280800'], // 佛山市
      [441900, '101281601'], // 东莞市
      [441300, '101280301'], // 惠州市
      [330100, '101210101'], // 杭州市
      [330200, '101210401'], // 宁波市
      [330300, '101210701'], // 温州市
      [330400, '101210301'], // 嘉兴市
      [330600, '101210501'], // 绍兴市
      [330700, '101210901'], // 金华市
      [331000, '101210601'], // 台州市
      [320100, '101190101'], // 南京市
      [320200, '101190201'], // 无锡市
      [320400, '101191101'], // 常州市
      [320500, '101190401'], // 苏州市
      [321000, '101190601'], // 扬州市
      [321100, '101190301'], // 镇江市
      [510100, '101270101'], // 成都市
      [610100, '101110101'], // 西安市
      [420100, '101200101'], // 武汉市
      [410100, '101180101'], // 郑州市
      [340100, '101220101'], // 合肥市
      [430100, '101250101'], // 长沙市
      [360100, '101240101'], // 南昌市
      [350100, '101230101'], // 福州市
      [350200, '101230201'], // 厦门市
      [350300, '101230401'], // 莆田市
      [350500, '101230501'], // 泉州市
      [530100, '101290101'], // 昆明市
      [520100, '101260101'], // 贵阳市
      [450100, '101300101'], // 南宁市
      [460100, '101310101'], // 海口市
      [460200, '101310201'], // 三亚市
      [130100, '101090101'], // 石家庄市
      [140100, '101100101'], // 太原市
      [150100, '101080101'], // 呼和浩特市
      [210100, '101070101'], // 沈阳市
      [210200, '101070201'], // 大连市
      [220100, '101060101'], // 长春市
      [230100, '101050101'], // 哈尔滨市
      [370100, '101120101'], // 济南市
      [370200, '101120201'], // 青岛市
      [370600, '101120501'], // 烟台市
      [410300, '101180901']  // 洛阳市
    ]);
    return codeMap.get(regionCode) || '101010100'; // 默认北京
  }

  /**
   * 根据城市代码获取城市名称
   */
  private getCityNameByCode(regionCode: number): string {
    const cityMap: Map<number, string> = new Map<number, string>([
      [110000, '北京市'],
      [120000, '天津市'],
      [310000, '上海市'],
      [500000, '重庆市'],
      [440100, '广州市'],
      [440300, '深圳市'],
      [440400, '珠海市'],
      [440600, '佛山市'],
      [441900, '东莞市'],
      [441300, '惠州市'],
      [330100, '杭州市'],
      [330200, '宁波市'],
      [330300, '温州市'],
      [330400, '嘉兴市'],
      [330600, '绍兴市'],
      [330700, '金华市'],
      [331000, '台州市'],
      [320100, '南京市'],
      [320200, '无锡市'],
      [320400, '常州市'],
      [320500, '苏州市'],
      [321000, '扬州市'],
      [321100, '镇江市'],
      [510100, '成都市'],
      [610100, '西安市'],
      [420100, '武汉市'],
      [410100, '郑州市'],
      [340100, '合肥市'],
      [430100, '长沙市'],
      [360100, '南昌市'],
      [350100, '福州市'],
      [350200, '厦门市'],
      [350300, '莆田市'],
      [350500, '泉州市'],
      [530100, '昆明市'],
      [520100, '贵阳市'],
      [450100, '南宁市'],
      [460100, '海口市'],
      [460200, '三亚市'],
      [130100, '石家庄市'],
      [140100, '太原市'],
      [150100, '呼和浩特市'],
      [210100, '沈阳市'],
      [210200, '大连市'],
      [220100, '长春市'],
      [230100, '哈尔滨市'],
      [370100, '济南市'],
      [370200, '青岛市'],
      [370600, '烟台市'],
      [410300, '洛阳市']
    ]);
    return cityMap.get(regionCode) || `城市${regionCode}`;
  }

  /**
   * 获取模拟天气数据（用于网络不可用时）
   */
  /*
  private getMockWeatherData(cityCode: number): WeatherModel {
    console.log('使用模拟天气数据，城市代码:', cityCode);
    
    const cityName: string = this.getCityNameByCode(cityCode);
    
    const weatherCast: casts = new casts(
      new Date().toISOString().split('T')[0],
      this.getWeekDayNumber(),
      '多云',
      '晴',
      25,
      20,
      '东南风',
      '东南风',
      '2级',
      '3级',
      25,
      20
    );

    const weatherForecast: forecasts = new forecasts(
      cityName,
      cityCode,
      [weatherCast]
    );

    return new WeatherModel(
      1,
      1,
      10000,
      [weatherForecast]
    );
  }
  */
}

let getweatherUtil = new getWeatherUtil()
export default getweatherUtil as getWeatherUtil